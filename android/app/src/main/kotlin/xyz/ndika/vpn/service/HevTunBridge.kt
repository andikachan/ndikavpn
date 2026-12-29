package xyz.ndika.vpn.service

import android.content.Context
import hev.htproxy.TProxyService
import java.io.File

/**
 * Wraps hev-socks5-tunnel.aar (`hev.htproxy.TProxyService`) to bridge an Android
 * TUN file descriptor into any local SOCKS5 proxy (SSH, SlowDNS, Hysteria2, UDP Custom, Psiphon).
 */
class HevTunBridge(private val context: Context) {

    @Volatile
    private var running: Boolean = false

    fun start(tunFd: Int, socksPort: Int = 10808, mtu: Int = 1400, udpMode: String = "udp"): Boolean {
        val yaml = buildString {
            appendLine("tunnel:")
            appendLine("  mtu: ${mtu.coerceIn(1280, 1500)}")
            appendLine("  ipv4: 10.10.10.1")
            appendLine("socks5:")
            appendLine("  port: $socksPort")
            appendLine("  address: 127.0.0.1")
            appendLine("  udp: '$udpMode'")
            appendLine("misc:")
            appendLine("  task-stack-size: 81920")
            appendLine("  connect-timeout: 5000")
            appendLine("  read-write-timeout: 60000")
            appendLine("  log-level: warn")
        }
        val cfgFile = File(context.filesDir, "hev-socks5-tunnel.yaml")
        cfgFile.writeText(yaml)
        val ok = runCatching { TProxyService.TProxyStartService(cfgFile.absolutePath, tunFd) }
            .getOrDefault(false)
        running = ok
        return ok
    }

    /** Returns pair of (totalTxBytes, totalRxBytes) if available. */
    fun stats(): Pair<Long, Long> {
        if (!running) return 0L to 0L
        return runCatching {
            val arr = TProxyService.TProxyGetStats() ?: return@runCatching 0L to 0L
            val tx = if (arr.size > 1) arr[1] else 0L
            val rx = if (arr.size > 3) arr[3] else 0L
            tx to rx
        }.getOrDefault(0L to 0L)
    }

    fun stop() {
        running = false
        runCatching { TProxyService.TProxyStopService() }
    }
}
