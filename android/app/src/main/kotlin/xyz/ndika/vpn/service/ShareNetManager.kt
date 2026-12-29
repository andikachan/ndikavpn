package xyz.ndika.vpn.service

import android.util.Base64
import java.io.BufferedInputStream
import java.io.InputStream
import java.io.OutputStream
import java.net.Inet4Address
import java.net.InetAddress
import java.net.InetSocketAddress
import java.net.NetworkInterface
import java.net.ServerSocket
import java.net.Socket
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicInteger

/**
 * High-speed Hotspot / Wi-Fi tethering sharing manager for ndikavpn.
 *
 * Modes:
 * - `nonroot`: High-throughput HTTP/HTTPS CONNECT proxy (64KB zero-delay relay) +
 *   `/proxy.pac` auto-config endpoint + optional Basic Auth. When Xray-core is
 *   already serving native Go HTTP/SOCKS5 inbounds on the LAN (`nativeXrayLan = true`),
 *   this manager avoids port conflicts and only serves `/proxy.pac`.
 * - `root`: Kernel-level transparent NAT + policy routing via `su` / `iptables` so
 *   hotspot clients get internet automatically at identical speed & latency (incl. UDP)
 *   without configuring any proxy.
 */
object ShareNetManager {

    private const val UPSTREAM_SOCKS_HOST = "127.0.0.1"
    private const val UPSTREAM_SOCKS_PORT = 10808
    private const val BUFFER_SIZE = 65536

    @Volatile
    var isRunning: Boolean = false
        private set

    @Volatile
    private var activeMode: String = "nonroot"

    @Volatile
    private var activeIp: String = ""

    @Volatile
    private var activeHttpPort: Int = 10809

    @Volatile
    private var activeSocksPort: Int = 10808

    @Volatile
    private var activePacPort: Int = 10809

    @Volatile
    private var activeTetherIf: String = ""

    @Volatile
    private var activeTunIf: String = ""

    @Volatile
    private var lastError: String = ""

    @Volatile
    private var nativeXrayLan: Boolean = false

    @Volatile
    private var authRequired: Boolean = false

    private val runningFlag = AtomicBoolean(false)
    private val activeClients = AtomicInteger(0)
    private var httpServer: ServerSocket? = null
    private var pacServer: ServerSocket? = null
    private var pool: ExecutorService? = null
    private var rootAppliedRules: Boolean = false
    private var rootSavedTetherIf: String = ""
    private var rootSavedTunIf: String = ""
    private var rootSavedSubnet: String = ""
    private var rootSavedDns: String = "1.1.1.1"
    private var rootSavedBlockedIpv6: Boolean = false

    fun resolveHttpPort(requested: Int): Int {
        val p = requested.coerceIn(1024, 65530)
        return if (p == UPSTREAM_SOCKS_PORT) 10809 else p
    }

    fun start(
        mode: String,
        httpPort: Int,
        basicAuth: Boolean,
        user: String,
        pass: String,
        xrayServingLan: Boolean,
        dnsPrimary: String = "1.1.1.1",
        ipv6Enabled: Boolean = false,
        onLog: (String, String) -> Unit
    ): Map<String, Any?> {
        stop(onLog)

        val resolvedHttp = resolveHttpPort(httpPort)
        val lanInfo = detectTetherInterfaceAndIp()
        activeIp = lanInfo?.second.orEmpty()
        activeTetherIf = lanInfo?.first.orEmpty()
        activeMode = mode.lowercase()
        activeHttpPort = resolvedHttp
        activeSocksPort = UPSTREAM_SOCKS_PORT
        nativeXrayLan = xrayServingLan
        authRequired = basicAuth && (user.isNotEmpty() || pass.isNotEmpty())
        lastError = ""

        if (activeMode == "root") {
            val ok = enableRootTransparent(
                dnsPrimary = dnsPrimary.ifBlank { "1.1.1.1" },
                ipv6Enabled = ipv6Enabled,
                onLog = onLog
            )
            isRunning = ok
            runningFlag.set(ok)
            return status()
        }

        // Non-root mode
        val exec = Executors.newCachedThreadPool()
        pool = exec
        runningFlag.set(true)

        return try {
            if (xrayServingLan) {
                // Xray-core already listens directly in Go on 0.0.0.0:10808 (SOCKS5)
                // and 0.0.0.0:<resolvedHttp> (HTTP) for maximum wire speed!
                val pacPort = if (resolvedHttp + 1 <= 65535) resolvedHttp + 1 else 10810
                activePacPort = pacPort
                val ps = ServerSocket()
                ps.reuseAddress = true
                ps.bind(InetSocketAddress("0.0.0.0", pacPort), 32)
                pacServer = ps
                exec.execute { acceptPacLoop(ps, resolvedHttp) }
                isRunning = true
                onLog(
                    "SHARENET",
                    "Share Net AKTIF (Native Xray Go — Full Speed): IP=${activeIp.ifEmpty { "hotspot" }} HTTP=$resolvedHttp SOCKS5=$UPSTREAM_SOCKS_PORT PAC=http://${activeIp.ifEmpty { "<ip>" }}:$pacPort/proxy.pac"
                )
            } else {
                // Universal high-speed relay forwarding all hotspot traffic into 127.0.0.1:10808
                activePacPort = resolvedHttp
                val expectedAuth = if (basicAuth && (user.isNotEmpty() || pass.isNotEmpty())) {
                    "Basic " + Base64.encodeToString("$user:$pass".toByteArray(Charsets.UTF_8), Base64.NO_WRAP)
                } else {
                    null
                }
                val ss = ServerSocket()
                ss.reuseAddress = true
                ss.receiveBufferSize = BUFFER_SIZE * 2
                ss.bind(InetSocketAddress("0.0.0.0", resolvedHttp), 128)
                httpServer = ss
                exec.execute { acceptHttpProxyLoop(ss, exec, expectedAuth, resolvedHttp) }
                isRunning = true
                onLog(
                    "SHARENET",
                    "Share Net AKTIF (High-Speed Relay 64KB): IP=${activeIp.ifEmpty { "hotspot" }} HTTP=$resolvedHttp PAC=http://${activeIp.ifEmpty { "<ip>" }}:$resolvedHttp/proxy.pac"
                )
            }
            status()
        } catch (e: Exception) {
            lastError = e.message ?: "Gagal membuka port Share Net."
            onLog("ERROR", "Share Net gagal: $lastError")
            stop(onLog)
            status()
        }
    }

    fun stop(onLog: ((String, String) -> Unit)? = null) {
        val wasRunning = isRunning || runningFlag.get() || rootAppliedRules
        runningFlag.set(false)
        isRunning = false
        nativeXrayLan = false

        runCatching { httpServer?.close() }
        httpServer = null
        runCatching { pacServer?.close() }
        pacServer = null
        runCatching { pool?.shutdownNow() }
        pool = null
        activeClients.set(0)

        if (rootAppliedRules) {
            disableRootTransparent(onLog)
        }
        if (wasRunning && onLog != null) {
            onLog("SHARENET", "Share Net dihentikan.")
        }
    }

    fun refreshLanIp() {
        val lanInfo = detectTetherInterfaceAndIp()
        if (lanInfo != null) {
            activeTetherIf = lanInfo.first
            activeIp = lanInfo.second
        }
    }

    fun status(): Map<String, Any?> {
        refreshLanIp()
        val ip = activeIp
        val pacUrl = if (ip.isNotEmpty() && isRunning) "http://$ip:$activePacPort/proxy.pac" else ""
        return mapOf(
            "running" to isRunning,
            "mode" to activeMode,
            "ip" to ip,
            "httpPort" to activeHttpPort,
            "socksPort" to activeSocksPort,
            "pacPort" to activePacPort,
            "pacUrl" to pacUrl,
            "clients" to activeClients.get(),
            "tetherInterface" to activeTetherIf,
            "tunInterface" to activeTunIf,
            "nativeXrayLan" to nativeXrayLan,
            "error" to lastError
        )
    }

    private fun acceptPacLoop(server: ServerSocket, proxyPort: Int) {
        while (runningFlag.get() && !server.isClosed) {
            val client = runCatching { server.accept() }.getOrNull() ?: break
            pool?.execute {
                client.use { s ->
                    runCatching {
                        s.soTimeout = 4000
                        val input = s.getInputStream()
                        val buf = ByteArray(1024)
                        val n = input.read(buf)
                        val reqLine = if (n > 0) String(buf, 0, n, Charsets.ISO_8859_1).lineSequence().firstOrNull().orEmpty() else ""
                        val host = s.localAddress.hostAddress ?: activeIp.ifEmpty { "127.0.0.1" }
                        if (reqLine.contains("/ndika-pair")) {
                            writePairJsonResponse(s.getOutputStream(), host)
                        } else {
                            writePacResponse(s.getOutputStream(), host, proxyPort)
                        }
                    }
                }
            }
        }
    }

    private fun acceptHttpProxyLoop(
        server: ServerSocket,
        exec: ExecutorService,
        expectedAuth: String?,
        proxyPort: Int
    ) {
        while (runningFlag.get() && !server.isClosed) {
            val client = runCatching { server.accept() }.getOrNull() ?: break
            exec.execute { handleHttpClient(client, exec, expectedAuth, proxyPort) }
        }
    }

    private fun handleHttpClient(
        client: Socket,
        exec: ExecutorService,
        expectedAuth: String?,
        proxyPort: Int
    ) {
        activeClients.incrementAndGet()
        var upstream: Socket? = null
        try {
            client.tcpNoDelay = true
            client.receiveBufferSize = BUFFER_SIZE * 2
            client.sendBufferSize = BUFFER_SIZE * 2
            client.soTimeout = 15000

            val cin = BufferedInputStream(client.getInputStream(), 8192)
            val cout = client.getOutputStream()

            val headerBytes = readHttpHeader(cin) ?: return
            val headerText = String(headerBytes, Charsets.ISO_8859_1)
            val lines = headerText.split("\r\n")
            if (lines.isEmpty()) return

            val reqParts = lines[0].split(" ")
            if (reqParts.size < 2) return
            val method = reqParts[0].uppercase()
            val target = reqParts[1]

            // Serve auto-pair discovery JSON for Android TV / no-camera clients
            if (method == "GET" && target.startsWith("/ndika-pair")) {
                val host = client.localAddress.hostAddress ?: activeIp.ifEmpty { "127.0.0.1" }
                writePairJsonResponse(cout, host)
                return
            }

            // Serve PAC script without auth so devices can auto-configure easily
            if (method == "GET" && (target == "/proxy.pac" || target == "/wpad.dat")) {
                val host = client.localAddress.hostAddress ?: activeIp.ifEmpty { "127.0.0.1" }
                writePacResponse(cout, host, proxyPort)
                return
            }

            // Enforce optional Basic Auth
            if (expectedAuth != null) {
                val authLine = lines.firstOrNull {
                    it.startsWith("Proxy-Authorization:", ignoreCase = true)
                }?.substringAfter(":")?.trim()
                if (authLine != expectedAuth) {
                    val reply = "HTTP/1.1 407 Proxy Authentication Required\r\n" +
                        "Proxy-Authenticate: Basic realm=\"ndikavpn\"\r\n" +
                        "Content-Length: 0\r\n\r\n"
                    cout.write(reply.toByteArray(Charsets.ISO_8859_1))
                    cout.flush()
                    return
                }
            }

            if (method == "CONNECT") {
                val hp = target.split(":")
                val destHost = hp[0].trim()
                val destPort = hp.getOrNull(1)?.toIntOrNull() ?: 443
                val up = dialViaSocks5(destHost, destPort) ?: return
                upstream = up
                cout.write("HTTP/1.1 200 Connection Established\r\n\r\n".toByteArray(Charsets.ISO_8859_1))
                cout.flush()
                client.soTimeout = 0
                up.soTimeout = 0
                val f1 = exec.submit { relay(cin, up.getOutputStream()) }
                relay(up.getInputStream(), cout)
                f1.cancel(true)
            } else {
                // Standard HTTP proxy request (e.g. GET http://example.com/path HTTP/1.1)
                val destHost: String
                val destPort: Int
                val relativePath: String
                if (target.startsWith("http://", ignoreCase = true)) {
                    val withoutScheme = target.substring(7)
                    val slashIdx = withoutScheme.indexOf('/')
                    val hostPort = if (slashIdx >= 0) withoutScheme.substring(0, slashIdx) else withoutScheme
                    relativePath = if (slashIdx >= 0) withoutScheme.substring(slashIdx) else "/"
                    if (hostPort.contains(":")) {
                        destHost = hostPort.substringBefore(":")
                        destPort = hostPort.substringAfter(":").toIntOrNull() ?: 80
                    } else {
                        destHost = hostPort
                        destPort = 80
                    }
                } else {
                    val hostHdr = lines.firstOrNull { it.startsWith("Host:", ignoreCase = true) }
                        ?.substringAfter(":")?.trim() ?: return
                    if (hostHdr.contains(":")) {
                        destHost = hostHdr.substringBefore(":")
                        destPort = hostHdr.substringAfter(":").toIntOrNull() ?: 80
                    } else {
                        destHost = hostHdr
                        destPort = 80
                    }
                    relativePath = target
                }

                val up = dialViaSocks5(destHost, destPort) ?: return
                upstream = up
                val uout = up.getOutputStream()

                val rebuilt = StringBuilder()
                rebuilt.append("$method $relativePath ${reqParts.getOrElse(2) { "HTTP/1.1" }}\r\n")
                for (i in 1 until lines.size) {
                    val line = lines[i]
                    if (line.isEmpty()) continue
                    if (line.startsWith("Proxy-Connection:", ignoreCase = true) ||
                        line.startsWith("Proxy-Authorization:", ignoreCase = true)
                    ) {
                        continue
                    }
                    rebuilt.append(line).append("\r\n")
                }
                rebuilt.append("\r\n")
                uout.write(rebuilt.toString().toByteArray(Charsets.ISO_8859_1))
                uout.flush()

                client.soTimeout = 0
                up.soTimeout = 0
                val f1 = exec.submit { relay(cin, uout) }
                relay(up.getInputStream(), cout)
                f1.cancel(true)
            }
        } catch (_: Exception) {
        } finally {
            runCatching { upstream?.close() }
            runCatching { client.close() }
            activeClients.decrementAndGet()
        }
    }

    private fun dialViaSocks5(destHost: String, destPort: Int): Socket? {
        val sock = Socket()
        return try {
            sock.tcpNoDelay = true
            sock.receiveBufferSize = BUFFER_SIZE * 2
            sock.sendBufferSize = BUFFER_SIZE * 2
            sock.connect(InetSocketAddress(UPSTREAM_SOCKS_HOST, UPSTREAM_SOCKS_PORT), 6000)
            sock.soTimeout = 12000
            val out = sock.getOutputStream()
            val input = sock.getInputStream()

            // Greeting: VER=5, NMETHODS=1, NO_AUTH=0
            out.write(byteArrayOf(0x05, 0x01, 0x00))
            out.flush()
            val g = readExact(input, 2)
            if (g[0].toInt() != 0x05 || g[1].toInt() != 0x00) {
                sock.close()
                return null
            }

            // CONNECT request using DOMAIN (lets remote/Xray resolve DNS with zero leak)
            val hostBytes = destHost.toByteArray(Charsets.US_ASCII)
            if (hostBytes.size > 255) {
                sock.close()
                return null
            }
            val req = ByteArray(4 + 1 + hostBytes.size + 2)
            req[0] = 0x05
            req[1] = 0x01 // CONNECT
            req[2] = 0x00
            req[3] = 0x03 // DOMAIN
            req[4] = hostBytes.size.toByte()
            System.arraycopy(hostBytes, 0, req, 5, hostBytes.size)
            req[5 + hostBytes.size] = ((destPort shr 8) and 0xFF).toByte()
            req[6 + hostBytes.size] = (destPort and 0xFF).toByte()
            out.write(req)
            out.flush()

            val resp = readExact(input, 4)
            if (resp[1].toInt() != 0x00) {
                sock.close()
                return null
            }
            // Drain bound address
            when (resp[3].toInt() and 0xFF) {
                0x01 -> readExact(input, 4 + 2)
                0x03 -> {
                    val len = input.read()
                    if (len > 0) readExact(input, len + 2)
                }
                0x04 -> readExact(input, 16 + 2)
            }
            sock
        } catch (_: Exception) {
            runCatching { sock.close() }
            null
        }
    }

    private fun writePairJsonResponse(out: OutputStream, host: String) {
        val mode = if (nativeXrayLan) "socks5" else "http"
        val body = "{\"app\":\"ndikavpn\",\"mode\":\"$mode\",\"host\":\"$host\",\"socksPort\":$activeSocksPort,\"httpPort\":$activeHttpPort,\"auth\":$authRequired}"
        val bodyBytes = body.toByteArray(Charsets.UTF_8)
        val hdr = "HTTP/1.1 200 OK\r\n" +
            "Content-Type: application/json\r\n" +
            "Content-Length: ${bodyBytes.size}\r\n" +
            "Connection: close\r\n\r\n"
        out.write(hdr.toByteArray(Charsets.ISO_8859_1))
        out.write(bodyBytes)
        out.flush()
    }

    private fun writePacResponse(out: OutputStream, host: String, port: Int) {
        val body = "function FindProxyForURL(url, host) {\n" +
            "  if (isPlainHostName(host) || shExpMatch(host, \"127.*\") || shExpMatch(host, \"192.168.*\") || shExpMatch(host, \"10.*\")) {\n" +
            "    return \"DIRECT\";\n" +
            "  }\n" +
            "  return \"PROXY $host:$port; DIRECT\";\n" +
            "}\n"
        val bodyBytes = body.toByteArray(Charsets.UTF_8)
        val hdr = "HTTP/1.1 200 OK\r\n" +
            "Content-Type: application/x-ns-proxy-autoconfig\r\n" +
            "Content-Length: ${bodyBytes.size}\r\n" +
            "Connection: close\r\n\r\n"
        out.write(hdr.toByteArray(Charsets.ISO_8859_1))
        out.write(bodyBytes)
        out.flush()
    }

    private fun readHttpHeader(input: InputStream): ByteArray? {
        val out = java.io.ByteArrayOutputStream(1024)
        var state = 0
        while (out.size() < 16384) {
            val b = input.read()
            if (b == -1) return null
            out.write(b)
            state = when {
                state == 0 && b == '\r'.code -> 1
                state == 1 && b == '\n'.code -> 2
                state == 2 && b == '\r'.code -> 3
                state == 3 && b == '\n'.code -> return out.toByteArray()
                b == '\r'.code -> 1
                else -> 0
            }
        }
        return null
    }

    private fun readExact(input: InputStream, len: Int): ByteArray {
        val buf = ByteArray(len)
        var off = 0
        while (off < len) {
            val n = input.read(buf, off, len - off)
            if (n < 0) throw java.io.EOFException()
            off += n
        }
        return buf
    }

    private fun relay(input: InputStream, output: OutputStream) {
        val buf = ByteArray(BUFFER_SIZE)
        try {
            while (runningFlag.get()) {
                val n = input.read(buf)
                if (n <= 0) break
                output.write(buf, 0, n)
                output.flush()
            }
        } catch (_: Exception) {
        }
    }

    private fun enableRootTransparent(
        dnsPrimary: String,
        ipv6Enabled: Boolean,
        onLog: (String, String) -> Unit
    ): Boolean {
        val tetherInfo = detectTetherInterfaceAndIp()
        val tetherIf = tetherInfo?.first ?: run {
            lastError = "Interface Hotspot/Tethering tidak terdeteksi. Nyalakan Hotspot Wi-Fi terlebih dahulu."
            onLog("ERROR", lastError)
            return false
        }
        val tunIf = detectTunInterface() ?: run {
            lastError = "Interface TUN VPN belum aktif. Hubungkan VPN terlebih dahulu."
            onLog("ERROR", lastError)
            return false
        }
        val ipParts = tetherInfo.second.split(".")
        val subnet = if (ipParts.size == 4) "${ipParts[0]}.${ipParts[1]}.${ipParts[2]}.0/24" else "192.168.43.0/24"
        val safeDns = if (Regex("^\\d{1,3}(\\.\\d{1,3}){3}$").matches(dnsPrimary.trim())) {
            dnsPrimary.trim()
        } else {
            "1.1.1.1"
        }

        activeTetherIf = tetherIf
        activeTunIf = tunIf

        val tableCmd = "ip route show table all | awk '/dev $tunIf/ {for(i=1;i<=NF;i++) if(" + "$" + "i==\"table\") {print " + "$" + "(i+1); exit}}'"
        val rules = mutableListOf(
            "sysctl -w net.ipv4.ip_forward=1",
            "iptables -t nat -I POSTROUTING -o $tunIf -j MASQUERADE",
            "iptables -I FORWARD -i $tetherIf -o $tunIf -j ACCEPT",
            "iptables -I FORWARD -i $tunIf -o $tetherIf -m state --state RELATED,ESTABLISHED -j ACCEPT",
            // Anti DNS leak: force all Hotspot DNS queries (UDP/TCP 53) into the VPN DNS server
            "iptables -t nat -I PREROUTING -i $tetherIf -p udp --dport 53 -j DNAT --to-destination $safeDns",
            "iptables -t nat -I PREROUTING -i $tetherIf -p tcp --dport 53 -j DNAT --to-destination $safeDns",
            // Route tether subnet through the VPN interface table
            "TBL=\"$" + "($tableCmd)\"; [ -n \"$" + "TBL\" ] && ip rule add from $subnet lookup \"$" + "TBL\" pref 8999 2>/dev/null || true"
        )
        // Anti IPv6 leak: drop forwarded IPv6 from Hotspot when VPN is IPv4-only
        if (!ipv6Enabled) {
            rules.add("ip6tables -I FORWARD -i $tetherIf -j DROP 2>/dev/null || true")
        }

        val (ok, out) = runSu(rules.joinToString(" && "))
        if (!ok) {
            lastError = "Gagal menerapkan aturan Root NAT: ${out.ifEmpty { "akses root ditolak" }}"
            onLog("ERROR", lastError)
            return false
        }
        rootAppliedRules = true
        rootSavedTetherIf = tetherIf
        rootSavedTunIf = tunIf
        rootSavedSubnet = subnet
        rootSavedDns = safeDns
        rootSavedBlockedIpv6 = !ipv6Enabled
        onLog(
            "SHARENET",
            "Root Transparent AKTIF: $tetherIf ($subnet) -> $tunIf | DNS→$safeDns | IPv6 LeakBlock=${!ipv6Enabled}"
        )
        return true
    }

    private fun disableRootTransparent(onLog: ((String, String) -> Unit)?) {
        val tetherIf = rootSavedTetherIf
        val tunIf = rootSavedTunIf
        val subnet = rootSavedSubnet
        val safeDns = rootSavedDns
        val blockedV6 = rootSavedBlockedIpv6
        rootAppliedRules = false
        rootSavedBlockedIpv6 = false
        if (tetherIf.isEmpty() || tunIf.isEmpty()) return
        val cleanup = mutableListOf(
            "iptables -t nat -D POSTROUTING -o $tunIf -j MASQUERADE 2>/dev/null || true",
            "iptables -D FORWARD -i $tetherIf -o $tunIf -j ACCEPT 2>/dev/null || true",
            "iptables -D FORWARD -i $tunIf -o $tetherIf -m state --state RELATED,ESTABLISHED -j ACCEPT 2>/dev/null || true",
            "iptables -t nat -D PREROUTING -i $tetherIf -p udp --dport 53 -j DNAT --to-destination $safeDns 2>/dev/null || true",
            "iptables -t nat -D PREROUTING -i $tetherIf -p tcp --dport 53 -j DNAT --to-destination $safeDns 2>/dev/null || true",
            "ip rule del from $subnet pref 8999 2>/dev/null || true"
        )
        if (blockedV6) {
            cleanup.add("ip6tables -D FORWARD -i $tetherIf -j DROP 2>/dev/null || true")
        }
        runSu(cleanup.joinToString(" ; "))
        onLog?.invoke("SHARENET", "Aturan Root NAT + DNS/IPv6 protection dibersihkan.")
    }

    private fun runSu(command: String): Pair<Boolean, String> {
        return runCatching {
            val p = ProcessBuilder("su", "-c", command).redirectErrorStream(true).start()
            val output = p.inputStream.bufferedReader().readText().trim()
            val code = p.waitFor()
            (code == 0) to output
        }.getOrElse { e -> false to (e.message ?: "su not available") }
    }

    private fun detectTunInterface(): String? {
        return runCatching {
            val ifaces = NetworkInterface.getNetworkInterfaces() ?: return null
            while (ifaces.hasMoreElements()) {
                val nif = ifaces.nextElement()
                if (!nif.isUp) continue
                val n = nif.name.lowercase()
                if (n.startsWith("tun") || n.startsWith("xray")) return nif.name
            }
            null
        }.getOrNull()
    }

    /** Returns (interfaceName, ipv4) preferring hotspot/tether interfaces over normal Wi-Fi. */
    fun detectTetherInterfaceAndIp(): Pair<String, String>? {
        return runCatching {
            val candidates = mutableListOf<Triple<Int, String, String>>()
            val ifaces = NetworkInterface.getNetworkInterfaces() ?: return null
            while (ifaces.hasMoreElements()) {
                val nif = ifaces.nextElement()
                if (!nif.isUp || nif.isLoopback) continue
                val name = nif.name.lowercase()
                if (name.startsWith("tun") || name.startsWith("xray") ||
                    name.startsWith("rmnet") || name.startsWith("ccmni") ||
                    name.startsWith("dummy") || name.startsWith("p2p")
                ) {
                    continue
                }
                val addrs = nif.inetAddresses
                while (addrs.hasMoreElements()) {
                    val addr = addrs.nextElement()
                    if (addr is Inet4Address && !addr.isLoopbackAddress && addr.isSiteLocalAddress) {
                        val ip = addr.hostAddress ?: continue
                        val priority = when {
                            name.startsWith("ap") || name.startsWith("swlan") || name.startsWith("softap") -> 1
                            name.startsWith("rndis") || name.startsWith("usb") -> 2
                            ip.startsWith("192.168.43.") || ip.startsWith("192.168.42.") || ip.startsWith("172.20.10.") -> 3
                            name.startsWith("wlan") || name.startsWith("eth") -> 4
                            else -> 5
                        }
                        candidates.add(Triple(priority, nif.name, ip))
                    }
                }
            }
            candidates.minByOrNull { it.first }?.let { it.second to it.third }
        }.getOrNull()
    }
}
