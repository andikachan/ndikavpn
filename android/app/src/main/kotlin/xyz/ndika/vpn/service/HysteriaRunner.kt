package xyz.ndika.vpn.service

import android.content.Context
import org.json.JSONObject
import java.io.File

/**
 * Runs Hysteria2 / UDP Custom profiles using the official `apernet/hysteria`
 * Android arm64 binary (`libhysteria.so`) paired with HevTunBridge.
 */
class HysteriaRunner(
    private val context: Context,
    private val onLog: (String, String) -> Unit
) {
    private var proc: Process? = null
    private var hevBridge: HevTunBridge? = null

    fun start(profileJson: String, tunFd: Int, mtu: Int): Boolean {
        val bin = File(context.applicationInfo.nativeLibraryDir, "libhysteria.so")
        if (!bin.exists()) {
            onLog("ERROR", "Binary libhysteria.so tidak ditemukan di build ini.")
            return false
        }

        val p = JSONObject(profileJson)
        val host = p.optString("host").trim()
        val port = p.optInt("port", 443).let { if (it <= 0) 443 else it }
        val portRange = p.optString("hy2PortRange").trim()
        val serverAddr = when {
            portRange.isNotEmpty() && !host.contains(":") -> "$host:$portRange"
            host.contains(":") -> host
            else -> "$host:$port"
        }
        val auth = p.optString("password").ifEmpty { p.optString("username") }
        val sni = p.optString("sni").trim().ifEmpty { host.substringBefore(":") }
        val insecure = p.optBoolean("allowInsecure", true)
        val obfs = p.optString("hy2Obfs").trim()
        val obfsPass = p.optString("hy2ObfsPassword").trim()
        val upMbps = p.optInt("hy2UpMbps", 50).coerceAtLeast(1)
        val downMbps = p.optInt("hy2DownMbps", 100).coerceAtLeast(1)

        val yaml = buildString {
            appendLine("server: $serverAddr")
            if (auth.isNotEmpty()) appendLine("auth: \"$auth\"")
            appendLine("tls:")
            appendLine("  sni: \"$sni\"")
            appendLine("  insecure: $insecure")
            if (obfs.isNotEmpty()) {
                appendLine("obfs:")
                appendLine("  type: $obfs")
                if (obfs == "salamander" && obfsPass.isNotEmpty()) {
                    appendLine("  salamander:")
                    appendLine("    password: \"$obfsPass\"")
                }
            }
            appendLine("bandwidth:")
            appendLine("  up: $upMbps mbps")
            appendLine("  down: $downMbps mbps")
            appendLine("socks5:")
            appendLine("  listen: 127.0.0.1:10808")
        }

        val cfgFile = File(context.filesDir, "hysteria_client.yaml")
        cfgFile.writeText(yaml)
        onLog("HYSTERIA", "Menjalankan Hysteria2/UDP -> $serverAddr")

        val process = ProcessBuilder(bin.absolutePath, "client", "-c", cfgFile.absolutePath)
            .redirectErrorStream(true)
            .start()
        proc = process

        Thread {
            runCatching {
                process.inputStream.bufferedReader().useLines { lines ->
                    lines.forEach { onLog("HYSTERIA", it.take(180)) }
                }
            }
        }.start()

        Thread.sleep(700)
        if (!process.isAlive) {
            onLog("ERROR", "Hysteria2 berhenti lebih awal (exit=${process.exitValue()}).")
            return false
        }

        val hev = HevTunBridge(context)
        if (!hev.start(tunFd = tunFd, socksPort = 10808, mtu = mtu, udpMode = "udp")) {
            onLog("ERROR", "Gagal memulai hev-socks5-tunnel untuk Hysteria2.")
            stop()
            return false
        }
        hevBridge = hev
        return true
    }

    fun stats(): Pair<Long, Long> = hevBridge?.stats() ?: (0L to 0L)

    fun stop() {
        runCatching { hevBridge?.stop() }
        hevBridge = null
        runCatching { proc?.destroy() }
        proc = null
    }
}
