package xyz.ndika.vpn.service

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Intent
import android.content.pm.PackageManager
import android.net.VpnService
import android.os.Build
import android.os.ParcelFileDescriptor
import android.util.Base64
import androidx.core.app.NotificationCompat
import go.Seq
import libv2ray.CoreCallbackHandler
import libv2ray.CoreController
import libv2ray.Libv2ray
import xyz.ndika.vpn.MainActivity
import xyz.ndika.vpn.R
import xyz.ndika.vpn.VpnEngineBridge
import java.security.MessageDigest
import java.util.concurrent.Executors
import java.util.concurrent.ScheduledExecutorService
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Unified foreground Android VpnService supporting ALL ndikavpn protocols:
 * - Xray-core (libv2ray.aar): VLESS, VMess, Trojan, Shadowsocks, WireGuard, SOCKS5, HTTP
 * - SSH + Payload + SSL/TLS-SNI + SlowDNS/DNSTT (JSch + libdnstt.so + hev-socks5-tunnel.aar)
 * - Hysteria2 & UDP Custom (libhysteria.so + hev-socks5-tunnel.aar)
 * - Psiphon (libpsiphon.so + hev-socks5-tunnel.aar)
 * - OpenVPN 3 Core (libovpn3.so)
 */
class NdikaVpnService : VpnService() {

    companion object {
        const val ACTION_START = "xyz.ndika.vpn.START"
        const val ACTION_STOP = "xyz.ndika.vpn.STOP"
        const val EXTRA_ENGINE = "engine" // xray | ssh | hysteria | psiphon | openvpn
        const val EXTRA_CONFIG_JSON = "config_json"
        const val EXTRA_PROFILE_JSON = "profile_json"
        const val EXTRA_PROFILE_NAME = "profile_name"
        const val EXTRA_MTU = "mtu"
        const val EXTRA_DNS_PRIMARY = "dns_primary"
        const val EXTRA_DNS_FALLBACK = "dns_fallback"
        const val EXTRA_IPV6 = "ipv6"
        const val EXTRA_APP_ROUTING_MODE = "app_routing_mode"
        const val EXTRA_ROUTED_PACKAGES = "routed_packages"
        const val EXTRA_SHARE_NET_ENABLED = "share_net_enabled"
        const val EXTRA_SHARE_NET_MODE = "share_net_mode"
        const val EXTRA_SHARE_NET_HTTP_PORT = "share_net_http_port"
        const val EXTRA_SHARE_NET_BASIC_AUTH = "share_net_basic_auth"
        const val EXTRA_SHARE_NET_USER = "share_net_user"
        const val EXTRA_SHARE_NET_PASS = "share_net_pass"

        private const val CHANNEL_ID = "ndikavpn_tunnel"
        private const val NOTIFICATION_ID = 1001

        @Volatile
        var isRunning: Boolean = false
            private set

        @Volatile
        var currentEngine: String = "xray"
            private set

        @Volatile
        var xrayServingLan: Boolean = false
            private set

        private val coreEnvReady = AtomicBoolean(false)
    }

    private var vpnInterface: ParcelFileDescriptor? = null
    private var coreController: CoreController? = null
    private var sshRunner: SshEngineRunner? = null
    private var hysteriaRunner: HysteriaRunner? = null
    private var psiphonRunner: PsiphonRunner? = null
    private var openVpnRunner: OpenVpn3Runner? = null
    private var activeEngine: String = "xray"
    private var worker: ScheduledExecutorService? = null
    private val stopping = AtomicBoolean(false)
    private var totalRx: Long = 0L
    private var totalTx: Long = 0L
    private var prevTxCounter: Long = 0L
    private var prevRxCounter: Long = 0L
    private var activeProfileName: String = "ndikavpn"
    private var tickCount: Long = 0L
    private var lastPingMs: Int? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> {
                stopTunnel()
                return START_NOT_STICKY
            }
            ACTION_START -> {
                stopping.set(false)
                activeEngine = intent.getStringExtra(EXTRA_ENGINE) ?: "xray"
                activeProfileName = intent.getStringExtra(EXTRA_PROFILE_NAME) ?: "ndikavpn"
                ensureChannel()
                startForeground(NOTIFICATION_ID, buildNotification("Menghubungkan ke $activeProfileName..."))
                startTunnelAsync(intent)
                return START_STICKY
            }
        }
        return START_NOT_STICKY
    }

    private fun startTunnelAsync(intent: Intent) {
        val exec = worker ?: Executors.newSingleThreadScheduledExecutor().also { worker = it }
        exec.execute {
            try {
                teardownAllEngines()
                val mtu = intent.getIntExtra(EXTRA_MTU, 1400).coerceIn(1280, 1500)
                val profileJson = intent.getStringExtra(EXTRA_PROFILE_JSON).orEmpty()
                val configJson = intent.getStringExtra(EXTRA_CONFIG_JSON).orEmpty()

                totalRx = 0L
                totalTx = 0L
                prevTxCounter = 0L
                prevRxCounter = 0L
                tickCount = 0L
                lastPingMs = null

                if (activeEngine == "openvpn") {
                    currentEngine = "openvpn"
                    xrayServingLan = false
                    emitLog("essential", "OVPN3", "Memulai OpenVPN 3 Core untuk $activeProfileName...")
                    val runner = OpenVpn3Runner(
                        vpnService = this,
                        onState = { status, msg ->
                            if (status == "connected") {
                                isRunning = true
                                maybeStartShareNet(intent)
                                startStatsLoop(exec)
                                updateNotification("Terhubung • $activeProfileName")
                            } else if (status == "disconnected" || status == "failed") {
                                isRunning = false
                                ShareNetManager.stop { tag, m -> emitLog("normal", tag, m) }
                            }
                            VpnEngineBridge.emit(
                                mapOf("type" to "state", "status" to status, "message" to msg)
                            )
                        },
                        onLog = { tag, msg -> emitLog("normal", tag, msg) }
                    )
                    openVpnRunner = runner
                    if (!runner.start(profileJson, activeProfileName, mtu)) {
                        emitFailed("OVPN_START_ERROR", "Gagal memulai OpenVPN 3 Core.")
                        teardownAllEngines()
                        stopSelfClean()
                    }
                    return@execute
                }

                emitLog("essential", "VPN", "Membangun antarmuka TUN ($activeEngine) untuk $activeProfileName...")
                val pfd = establishTun(intent)
                if (pfd == null) {
                    emitFailed("TUN_ESTABLISH_FAILED", "Android menolak pembuatan antarmuka TUN. Pastikan tidak ada VPN lain yang aktif.")
                    stopSelfClean()
                    return@execute
                }
                vpnInterface = pfd

                val ok: Boolean = when (activeEngine) {
                    "ssh" -> {
                        val runner = SshEngineRunner(this) { tag, msg -> emitLog("normal", tag, msg) }
                        sshRunner = runner
                        runner.start(profileJson, pfd.fd, mtu)
                    }
                    "hysteria" -> {
                        val runner = HysteriaRunner(this) { tag, msg -> emitLog("normal", tag, msg) }
                        hysteriaRunner = runner
                        runner.start(profileJson, pfd.fd, mtu)
                    }
                    "psiphon" -> {
                        val runner = PsiphonRunner(this) { tag, msg -> emitLog("normal", tag, msg) }
                        psiphonRunner = runner
                        runner.start(profileJson, pfd.fd, mtu)
                    }
                    else -> startXrayCore(configJson, pfd.fd)
                }

                if (!ok) {
                    emitFailed("${activeEngine.uppercase()}_START_ERROR", "Gagal menjalankan engine $activeEngine. Periksa tab Log.")
                    teardownAllEngines()
                    stopSelfClean()
                    return@execute
                }

                isRunning = true
                currentEngine = activeEngine
                val shareEnabled = intent.getBooleanExtra(EXTRA_SHARE_NET_ENABLED, false)
                val shareMode = intent.getStringExtra(EXTRA_SHARE_NET_MODE) ?: "nonroot"
                xrayServingLan = (activeEngine == "xray" && shareEnabled && shareMode == "nonroot")
                maybeStartShareNet(intent)
                VpnEngineBridge.emit(
                    mapOf(
                        "type" to "state",
                        "status" to "connected",
                        "message" to "Terhubung ke $activeProfileName (${activeEngine.uppercase()})"
                    )
                )
                updateNotification("Terhubung • $activeProfileName")
                startStatsLoop(exec)
            } catch (e: Exception) {
                emitLog("essential", "ERROR", "Gagal memulai tunnel: ${e.message}")
                emitFailed("START_ERROR", e.message ?: "Gagal menjalankan engine VPN.")
                teardownAllEngines()
                stopSelfClean()
            }
        }
    }

    private fun startXrayCore(configJson: String, tunFd: Int): Boolean {
        if (configJson.isEmpty()) {
            emitLog("essential", "ERROR", "Konfigurasi Xray kosong.")
            return false
        }
        initXrayEnv()
        val controller = Libv2ray.newCoreController(object : CoreCallbackHandler {
            override fun startup(): Long {
                emitLog("normal", "XRAY", "Core started (${Libv2ray.checkVersionX()})")
                return 0L
            }

            override fun shutdown(): Long {
                emitLog("normal", "XRAY", "Core stopped")
                return 0L
            }

            override fun onEmitStatus(l: Long, s: String?): Long {
                if (!s.isNullOrBlank()) emitLog("detailed", "XRAY", s)
                return 0L
            }
        })
        coreController = controller
        emitLog("normal", "XRAY", "Menjalankan Xray-core dengan TUN fd=$tunFd...")
        controller.startLoop(configJson, tunFd)
        return true
    }

    private fun initXrayEnv() {
        if (coreEnvReady.compareAndSet(false, true)) {
            try {
                Seq.setContext(applicationContext)
                val assetDir = filesDir.absolutePath
                val rawKey = "$packageName:${Build.MODEL}:xudp"
                val digest32 = MessageDigest.getInstance("SHA-256")
                    .digest(rawKey.toByteArray())
                // Xray common/xudp decodes BaseKey with base64.RawURLEncoding and requires exactly 32 bytes.
                val key = Base64.encodeToString(
                    digest32,
                    Base64.URL_SAFE or Base64.NO_WRAP or Base64.NO_PADDING
                )
                Libv2ray.initCoreEnv(assetDir, key)
            } catch (e: Exception) {
                coreEnvReady.set(false)
                throw e
            }
        }
    }

    private fun establishTun(intent: Intent): ParcelFileDescriptor? {
        val mtu = intent.getIntExtra(EXTRA_MTU, 1400).coerceIn(1280, 1500)
        val dnsPrimary = intent.getStringExtra(EXTRA_DNS_PRIMARY)?.ifBlank { "1.1.1.1" } ?: "1.1.1.1"
        val dnsFallback = intent.getStringExtra(EXTRA_DNS_FALLBACK)?.ifBlank { "8.8.8.8" } ?: "8.8.8.8"
        val ipv6 = intent.getBooleanExtra(EXTRA_IPV6, false)
        val routingMode = intent.getStringExtra(EXTRA_APP_ROUTING_MODE) ?: "all"
        val packages = intent.getStringArrayListExtra(EXTRA_ROUTED_PACKAGES) ?: arrayListOf()

        val builder = Builder()
            .setSession(activeProfileName)
            .setMtu(mtu)
            .addAddress("10.10.10.1", 30)
            .addRoute("0.0.0.0", 0)
            .addDnsServer(dnsPrimary)

        if (dnsFallback != dnsPrimary) builder.addDnsServer(dnsFallback)
        if (ipv6) {
            runCatching {
                builder.addAddress("fd00:10::1", 126)
                builder.addRoute("::", 0)
            }
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            builder.setMetered(false)
        }

        val selfPkg = packageName
        when (routingMode) {
            "only" -> {
                val filtered = packages.filter { it.isNotBlank() && it != selfPkg }
                if (filtered.isEmpty()) {
                    builder.addDisallowedApplication(selfPkg)
                } else {
                    for (pkg in filtered) runCatching { builder.addAllowedApplication(pkg) }
                }
            }
            "exclude" -> {
                runCatching { builder.addDisallowedApplication(selfPkg) }
                for (pkg in packages) {
                    if (pkg.isNotBlank()) runCatching { builder.addDisallowedApplication(pkg) }
                }
            }
            else -> {
                try {
                    builder.addDisallowedApplication(selfPkg)
                } catch (_: PackageManager.NameNotFoundException) {
                }
            }
        }

        return builder.establish()
    }

    private fun startStatsLoop(exec: ScheduledExecutorService) {
        exec.scheduleAtFixedRate({
            if (!isRunning || stopping.get()) return@scheduleAtFixedRate
            try {
                var rxBps = 0L
                var txBps = 0L

                if (activeEngine == "xray") {
                    val ctrl = coreController ?: return@scheduleAtFixedRate
                    val raw = ctrl.queryAllOutboundTrafficStats()
                    if (!raw.isNullOrBlank()) {
                        for (entry in raw.split(";")) {
                            val parts = entry.split(",")
                            if (parts.size == 3 && parts[0] == "proxy") {
                                val value = parts[2].toLongOrNull() ?: 0L
                                if (parts[1] == "downlink") rxBps += value
                                if (parts[1] == "uplink") txBps += value
                            }
                        }
                    }
                    totalRx += rxBps
                    totalTx += txBps
                    if (tickCount % 10L == 0L) {
                        val delay = runCatching {
                            ctrl.measureDelay("https://cp.cloudflare.com/generate_204")
                        }.getOrNull()
                        if (delay != null && delay > 0L) lastPingMs = delay.toInt()
                    }
                } else {
                    val (curTx, curRx) = when (activeEngine) {
                        "ssh" -> sshRunner?.stats() ?: (0L to 0L)
                        "hysteria" -> hysteriaRunner?.stats() ?: (0L to 0L)
                        "psiphon" -> psiphonRunner?.stats() ?: (0L to 0L)
                        "openvpn" -> openVpnRunner?.stats() ?: (0L to 0L)
                        else -> 0L to 0L
                    }
                    txBps = (curTx - prevTxCounter).coerceAtLeast(0L)
                    rxBps = (curRx - prevRxCounter).coerceAtLeast(0L)
                    prevTxCounter = curTx
                    prevRxCounter = curRx
                    totalTx = curTx
                    totalRx = curRx
                }
                tickCount++

                val payload = mutableMapOf<String, Any?>(
                    "type" to "traffic",
                    "rxBps" to rxBps,
                    "txBps" to txBps,
                    "totalRx" to totalRx,
                    "totalTx" to totalTx
                )
                lastPingMs?.let { payload["pingMs"] = it }
                VpnEngineBridge.emit(payload)

                updateNotification(
                    "↓ ${formatRate(rxBps)}  ↑ ${formatRate(txBps)}" +
                        (lastPingMs?.let { "  •  $it ms" } ?: "")
                )
            } catch (_: Exception) {
            }
        }, 1, 1, TimeUnit.SECONDS)
    }

    private fun stopTunnel() {
        if (!stopping.compareAndSet(false, true)) return
        isRunning = false
        val exec = worker
        worker = null
        if (exec != null) {
            exec.execute {
                teardownAllEngines()
                emitDisconnected()
                stopSelfClean()
                exec.shutdown()
            }
        } else {
            teardownAllEngines()
            emitDisconnected()
            stopSelfClean()
        }
    }

    private fun maybeStartShareNet(intent: Intent) {
        if (!intent.getBooleanExtra(EXTRA_SHARE_NET_ENABLED, false)) return
        val mode = intent.getStringExtra(EXTRA_SHARE_NET_MODE) ?: "nonroot"
        val port = intent.getIntExtra(EXTRA_SHARE_NET_HTTP_PORT, 10809)
        val basicAuth = intent.getBooleanExtra(EXTRA_SHARE_NET_BASIC_AUTH, false)
        val user = intent.getStringExtra(EXTRA_SHARE_NET_USER).orEmpty()
        val pass = intent.getStringExtra(EXTRA_SHARE_NET_PASS).orEmpty()
        val dnsPrimary = intent.getStringExtra(EXTRA_DNS_PRIMARY)?.ifBlank { "1.1.1.1" } ?: "1.1.1.1"
        val ipv6Enabled = intent.getBooleanExtra(EXTRA_IPV6, false)
        ShareNetManager.start(
            mode = mode,
            httpPort = port,
            basicAuth = basicAuth,
            user = user,
            pass = pass,
            xrayServingLan = xrayServingLan,
            dnsPrimary = dnsPrimary,
            ipv6Enabled = ipv6Enabled
        ) { tag, msg -> emitLog("normal", tag, msg) }
    }

    private fun teardownAllEngines() {
        isRunning = false
        xrayServingLan = false
        runCatching { ShareNetManager.stop { tag, msg -> emitLog("normal", tag, msg) } }
        runCatching { coreController?.stopLoop() }
        coreController = null
        runCatching { sshRunner?.stop() }
        sshRunner = null
        runCatching { hysteriaRunner?.stop() }
        hysteriaRunner = null
        runCatching { psiphonRunner?.stop() }
        psiphonRunner = null
        runCatching { openVpnRunner?.stop() }
        openVpnRunner = null
        runCatching { vpnInterface?.close() }
        vpnInterface = null
    }

    private fun stopSelfClean() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
        stopSelf()
    }

    override fun onRevoke() {
        emitLog("essential", "VPN", "Izin VPN dicabut oleh sistem.")
        stopTunnel()
    }

    override fun onDestroy() {
        teardownAllEngines()
        worker?.shutdownNow()
        worker = null
        super.onDestroy()
    }

    private fun emitDisconnected() {
        VpnEngineBridge.emit(
            mapOf("type" to "state", "status" to "disconnected", "message" to "Tunnel dihentikan.")
        )
    }

    private fun emitFailed(code: String, message: String) {
        VpnEngineBridge.emit(
            mapOf("type" to "state", "status" to "failed", "errorCode" to code, "message" to message)
        )
    }

    private fun emitLog(level: String, tag: String, message: String) {
        VpnEngineBridge.emit(
            mapOf("type" to "log", "level" to level, "tag" to tag, "message" to message)
        )
    }

    private fun formatRate(bps: Long): String {
        if (bps < 1024L) return "$bps B/s"
        if (bps < 1024L * 1024L) return String.format("%.1f KB/s", bps / 1024.0)
        return String.format("%.2f MB/s", bps / (1024.0 * 1024.0))
    }

    private fun ensureChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val ch = NotificationChannel(CHANNEL_ID, "ndikavpn Tunnel", NotificationManager.IMPORTANCE_LOW)
            getSystemService(NotificationManager::class.java)?.createNotificationChannel(ch)
        }
    }

    private fun updateNotification(text: String) {
        val nm = getSystemService(NotificationManager::class.java) ?: return
        nm.notify(NOTIFICATION_ID, buildNotification(text))
    }

    private fun buildNotification(text: String): Notification {
        val openIntent = PendingIntent.getActivity(
            this, 0, Intent(this, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE
        )
        val stopIntent = PendingIntent.getService(
            this, 1,
            Intent(this, NdikaVpnService::class.java).apply { action = ACTION_STOP },
            PendingIntent.FLAG_IMMUTABLE
        )
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher_foreground)
            .setContentTitle("ndikavpn")
            .setContentText(text)
            .setContentIntent(openIntent)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .addAction(0, "Disconnect", stopIntent)
            .build()
    }
}
