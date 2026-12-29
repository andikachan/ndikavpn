package xyz.ndika.vpn.service

import android.content.Context
import com.jcraft.jsch.JSch
import com.jcraft.jsch.Session
import org.json.JSONObject
import java.io.File
import java.util.Properties

/**
 * Runs SSH tunnels (Direct / Custom HTTP Payload / SSL-TLS-SNI / SlowDNS-DNSTT)
 * via JSch + optional `libdnstt.so`, exposing local SOCKS5 on 127.0.0.1:10808
 * and bridging traffic through HevTunBridge.
 */
class SshEngineRunner(
    private val context: Context,
    private val onLog: (String, String) -> Unit
) {
    private var dnsttProc: Process? = null
    private var session: Session? = null
    private var socksServer: LocalSocks5Server? = null
    private var hevBridge: HevTunBridge? = null

    fun start(profileJson: String, tunFd: Int, mtu: Int): Boolean {
        val p = JSONObject(profileJson)
        var host = p.optString("host").trim()
        var port = p.optInt("port", 22).let { if (it <= 0) 22 else it }
        val user = p.optString("username").trim()
        val pass = p.optString("password")
        val method = p.optString("payloadMethod", "none").lowercase()
        val payload = p.optString("payload")
        val remoteProxy = p.optString("remoteProxy")
        val sni = p.optString("sni")
        val tlsVersion = p.optString("tlsVersion", "default")
        val allowInsecure = p.optBoolean("allowInsecure", true)

        if (method == "slowdns") {
            val dnsServer = p.optString("slowDnsServer", "1.1.1.1:53").trim()
            val nsDomain = p.optString("slowDnsNs").trim()
            val pubKey = p.optString("slowDnsPubKey").trim()
            if (nsDomain.isEmpty() || pubKey.isEmpty()) {
                onLog("ERROR", "SlowDNS membutuhkan NS Domain dan Public Key.")
                return false
            }
            val dnsttBin = File(context.applicationInfo.nativeLibraryDir, "libdnstt.so")
            if (!dnsttBin.exists()) {
                onLog("ERROR", "Binary libdnstt.so tidak ditemukan di build ini.")
                return false
            }
            val flag = when {
                dnsServer.startsWith("https://") -> "-doh"
                dnsServer.startsWith("tls://") -> "-dot"
                else -> "-udp"
            }
            val cleanDns = dnsServer.removePrefix("tls://")
            onLog("SLOWDNS", "Menjalankan DNSTT ($flag $cleanDns) -> 127.0.0.1:7000")
            dnsttProc = ProcessBuilder(
                dnsttBin.absolutePath,
                flag, cleanDns,
                "-pubkey", pubKey,
                nsDomain,
                "127.0.0.1:7000"
            ).redirectErrorStream(true).start()
            Thread.sleep(900)
            host = "127.0.0.1"
            port = 7000
        }

        if (host.isEmpty()) {
            onLog("ERROR", "Host SSH kosong.")
            return false
        }

        onLog("SSH", "Menghubungkan SSH ke $host:$port ($method)...")
        val jsch = JSch()
        val sess = jsch.getSession(user, host, port)
        sess.setPassword(pass)
        sess.setConfig(Properties().apply {
            put("StrictHostKeyChecking", "no")
            put("PreferredAuthentications", "password,keyboard-interactive,publickey")
        })
        sess.serverAliveInterval = 20000
        sess.serverAliveCountMax = 3
        sess.setSocketFactory(
            PayloadSslSocketFactory(
                method = method,
                remoteProxy = remoteProxy,
                payload = payload,
                sni = sni,
                tlsVersion = tlsVersion,
                allowInsecure = allowInsecure,
                onLog = { msg -> onLog("SSH", msg) }
            )
        )
        sess.connect(15000)
        session = sess
        onLog("SSH", "Autentikasi SSH berhasil!")

        val socks = LocalSocks5Server(sess, 10808)
        socks.start()
        socksServer = socks

        val hev = HevTunBridge(context)
        if (!hev.start(tunFd = tunFd, socksPort = 10808, mtu = mtu, udpMode = "tcp")) {
            onLog("ERROR", "Gagal memulai hev-socks5-tunnel.")
            stop()
            return false
        }
        hevBridge = hev
        onLog("SSH", "Tunnel aktif (SOCKS5 127.0.0.1:10808 -> hev-socks5-tunnel).")
        return true
    }

    fun stats(): Pair<Long, Long> {
        val s = socksServer
        return if (s != null) s.totalTx.get() to s.totalRx.get() else 0L to 0L
    }

    fun stop() {
        runCatching { hevBridge?.stop() }
        hevBridge = null
        runCatching { socksServer?.stop() }
        socksServer = null
        runCatching { session?.disconnect() }
        session = null
        runCatching { dnsttProc?.destroy() }
        dnsttProc = null
    }
}
