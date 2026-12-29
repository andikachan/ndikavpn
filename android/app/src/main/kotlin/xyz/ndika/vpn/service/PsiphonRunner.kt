package xyz.ndika.vpn.service

import android.content.Context
import org.json.JSONObject
import java.io.File

/**
 * Runs Psiphon via the standalone Go ConsoleClient (`libpsiphon.so`) to avoid
 * `go.Seq` / `libgojni.so` class collisions with Xray-core (`libv2ray.aar`).
 */
class PsiphonRunner(
    private val context: Context,
    private val onLog: (String, String) -> Unit
) {
    private var proc: Process? = null
    private var hevBridge: HevTunBridge? = null

    fun start(profileJson: String, tunFd: Int, mtu: Int): Boolean {
        val bin = File(context.applicationInfo.nativeLibraryDir, "libpsiphon.so")
        if (!bin.exists()) {
            onLog("ERROR", "Binary libpsiphon.so tidak ditemukan di build ini.")
            return false
        }

        val p = JSONObject(profileJson)
        val raw = p.optString("rawConfig").trim()
        val dataDir = File(context.filesDir, "psiphon_data").apply { mkdirs() }

        val configJson: String = if (raw.startsWith("{")) {
            val obj = JSONObject(raw)
            obj.put("LocalSocksProxyPort", 10808)
            obj.put("LocalHttpProxyPort", 0)
            obj.put("DataRootDirectory", dataDir.absolutePath)
            obj.toString()
        } else {
            JSONObject().apply {
                put("PropagationChannelId", "FFFFFFFFFFFFFFFF")
                put("SponsorId", "FFFFFFFFFFFFFFFF")
                put("LocalSocksProxyPort", 10808)
                put("LocalHttpProxyPort", 0)
                put("DataRootDirectory", dataDir.absolutePath)
                if (raw.isNotEmpty()) put("TargetServerEntry", raw)
            }.toString()
        }

        val cfgFile = File(dataDir, "psiphon.config")
        cfgFile.writeText(configJson)
        onLog("PSIPHON", "Menjalankan Psiphon ConsoleClient...")

        val process = ProcessBuilder(
            bin.absolutePath,
            "-config", cfgFile.absolutePath,
            "-dataRootDirectory", dataDir.absolutePath,
            "-listenInterface", "127.0.0.1"
        ).redirectErrorStream(true).start()
        proc = process

        Thread {
            runCatching {
                process.inputStream.bufferedReader().useLines { lines ->
                    lines.forEach { onLog("PSIPHON", it.take(180)) }
                }
            }
        }.start()

        Thread.sleep(900)
        if (!process.isAlive) {
            onLog("ERROR", "Psiphon berhenti lebih awal (exit=${process.exitValue()}).")
            return false
        }

        val hev = HevTunBridge(context)
        if (!hev.start(tunFd = tunFd, socksPort = 10808, mtu = mtu, udpMode = "tcp")) {
            onLog("ERROR", "Gagal memulai hev-socks5-tunnel untuk Psiphon.")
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
