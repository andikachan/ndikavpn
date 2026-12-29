package xyz.ndika.vpn

import android.app.Activity
import android.app.UiModeManager
import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.net.ConnectivityManager
import android.net.Uri
import android.net.VpnService
import android.net.wifi.WifiManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject
import xyz.ndika.vpn.service.NdikaVpnService
import xyz.ndika.vpn.service.ShareNetManager
import xyz.ndika.vpn.service.XrayConfigBuilder
import java.io.File
import java.security.MessageDigest

class VpnEngineBridge(
    private val activity: Activity,
    messenger: BinaryMessenger
) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    companion object {
        const val METHOD_CHANNEL = "xyz.ndika.vpn/methods"
        const val EVENT_CHANNEL = "xyz.ndika.vpn/events"
        const val REQ_VPN_PERMISSION = 4091

        private val mainHandler = Handler(Looper.getMainLooper())

        @Volatile
        private var eventSink: EventChannel.EventSink? = null

        fun emit(payload: Map<String, Any?>) {
            mainHandler.post {
                runCatching { eventSink?.success(payload) }
            }
        }
    }

    private val methodChannel = MethodChannel(messenger, METHOD_CHANNEL)
    private val eventChannel = EventChannel(messenger, EVENT_CHANNEL)
    private var pendingVpnResult: MethodChannel.Result? = null

    init {
        methodChannel.setMethodCallHandler(this)
        eventChannel.setStreamHandler(this)
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
        if (NdikaVpnService.isRunning) {
            emit(mapOf("type" to "state", "status" to "connected", "message" to "Terhubung"))
        }
    }

    override fun onCancel(arguments: Any?) {
        eventSink = null
    }

    private fun hasAnyEngine(): Boolean {
        val dir = File(activity.applicationInfo.nativeLibraryDir)
        val hasXray = runCatching { Class.forName("libv2ray.Libv2ray"); true }.getOrDefault(false)
        val hasHev = File(dir, "libhev-socks5-tunnel.so").exists()
        val hasOvpn = File(dir, "libovpn3.so").exists()
        val hasHy2 = File(dir, "libhysteria.so").exists()
        return hasXray || hasHev || hasOvpn || hasHy2
    }

    @Suppress("UNCHECKED_CAST")
    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "isEngineAvailable" -> result.success(hasAnyEngine())
            "getHardwareId" -> result.success(computeHardwareId())
            "prepareVpn" -> {
                if (!hasAnyEngine()) {
                    result.success(false)
                    return
                }
                val intent = VpnService.prepare(activity)
                if (intent == null) {
                    result.success(true)
                } else {
                    pendingVpnResult = result
                    activity.startActivityForResult(intent, REQ_VPN_PERMISSION)
                }
            }
            "startTunnel" -> {
                val args = call.arguments as? Map<String, Any?> ?: emptyMap()
                val profile = args["profile"] as? Map<String, Any?> ?: emptyMap()
                val settings = args["settings"] as? Map<String, Any?> ?: emptyMap()
                val routingRules = (args["routingRules"] as? List<*>)
                    ?.mapNotNull { it as? Map<String, Any?> }
                    .orEmpty()

                val protocol = (profile["protocol"] as? String)?.lowercase()?.trim().orEmpty()
                val engine = when (protocol) {
                    "ssh" -> "ssh"
                    "hysteria2", "udpcustom" -> "hysteria"
                    "psiphon" -> "psiphon"
                    "openvpn" -> "openvpn"
                    else -> "xray"
                }

                var configJson = ""
                if (engine == "xray") {
                    val built = XrayConfigBuilder.build(profile, settings, routingRules)
                    if (!built.ok) {
                        result.success(
                            mapOf("ok" to false, "code" to built.errorCode, "message" to built.errorMessage)
                        )
                        return
                    }
                    configJson = built.json
                }

                val routed = (settings["routedPackages"] as? List<*>)
                    ?.mapNotNull { it?.toString() }
                    ?.let { ArrayList(it) }
                    ?: arrayListOf()

                val startIntent = Intent(activity, NdikaVpnService::class.java).apply {
                    action = NdikaVpnService.ACTION_START
                    putExtra(NdikaVpnService.EXTRA_ENGINE, engine)
                    putExtra(NdikaVpnService.EXTRA_CONFIG_JSON, configJson)
                    putExtra(NdikaVpnService.EXTRA_PROFILE_JSON, JSONObject(profile).toString())
                    putExtra(NdikaVpnService.EXTRA_PROFILE_NAME, (profile["name"] as? String) ?: "ndikavpn")
                    putExtra(NdikaVpnService.EXTRA_MTU, (settings["mtu"] as? Number)?.toInt() ?: 1400)
                    putExtra(NdikaVpnService.EXTRA_DNS_PRIMARY, (settings["dnsPrimaryV4"] as? String) ?: "1.1.1.1")
                    putExtra(NdikaVpnService.EXTRA_DNS_FALLBACK, (settings["dnsFallbackV4"] as? String) ?: "8.8.8.8")
                    putExtra(NdikaVpnService.EXTRA_IPV6, settings["ipv6Enabled"] as? Boolean ?: false)
                    putExtra(NdikaVpnService.EXTRA_APP_ROUTING_MODE, (settings["appRoutingMode"] as? String) ?: "all")
                    putStringArrayListExtra(NdikaVpnService.EXTRA_ROUTED_PACKAGES, routed)
                    putExtra(NdikaVpnService.EXTRA_SHARE_NET_ENABLED, settings["shareNetEnabled"] as? Boolean ?: false)
                    putExtra(NdikaVpnService.EXTRA_SHARE_NET_MODE, (settings["shareNetMode"] as? String) ?: "nonroot")
                    putExtra(NdikaVpnService.EXTRA_SHARE_NET_HTTP_PORT, (settings["shareNetHttpPort"] as? Number)?.toInt() ?: 10809)
                    putExtra(NdikaVpnService.EXTRA_SHARE_NET_BASIC_AUTH, settings["shareNetBasicAuth"] as? Boolean ?: false)
                    putExtra(NdikaVpnService.EXTRA_SHARE_NET_USER, (settings["shareNetUser"] as? String).orEmpty())
                    putExtra(NdikaVpnService.EXTRA_SHARE_NET_PASS, (settings["shareNetPass"] as? String).orEmpty())
                }

                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    activity.startForegroundService(startIntent)
                } else {
                    activity.startService(startIntent)
                }
                result.success(
                    mapOf("ok" to true, "code" to "STARTING", "message" to "NdikaVpnService ($engine) dimulai.")
                )
            }
            "stopTunnel" -> {
                activity.startService(Intent(activity, NdikaVpnService::class.java).apply {
                    action = NdikaVpnService.ACTION_STOP
                })
                result.success(true)
            }
            "setShareNet" -> {
                val args = call.arguments as? Map<String, Any?> ?: emptyMap()
                val enabled = args["enabled"] as? Boolean ?: false
                val mode = (args["mode"] as? String) ?: "nonroot"
                val httpPort = (args["httpPort"] as? Number)?.toInt() ?: 10809
                val basicAuth = args["basicAuth"] as? Boolean ?: false
                val user = (args["user"] as? String).orEmpty()
                val pass = (args["pass"] as? String).orEmpty()
                val dnsPrimary = (args["dnsPrimary"] as? String)?.ifBlank { "1.1.1.1" } ?: "1.1.1.1"
                val ipv6Enabled = args["ipv6Enabled"] as? Boolean ?: false
                if (!enabled) {
                    ShareNetManager.stop { tag, msg ->
                        emit(mapOf("type" to "log", "level" to "normal", "tag" to tag, "message" to msg))
                    }
                    result.success(ShareNetManager.status())
                } else {
                    Thread {
                        val st = ShareNetManager.start(
                            mode = mode,
                            httpPort = httpPort,
                            basicAuth = basicAuth,
                            user = user,
                            pass = pass,
                            xrayServingLan = NdikaVpnService.xrayServingLan && mode == "nonroot",
                            dnsPrimary = dnsPrimary,
                            ipv6Enabled = ipv6Enabled
                        ) { tag, msg ->
                            emit(mapOf("type" to "log", "level" to "normal", "tag" to tag, "message" to msg))
                        }
                        mainHandler.post { result.success(st) }
                    }.start()
                }
            }
            "getShareNetStatus" -> result.success(ShareNetManager.status())
            "getWifiGatewayIp" -> result.success(detectWifiGatewayIp())
            "isAndroidTv" -> result.success(checkIsAndroidTv())
            "openHotspotSettings" -> {
                val tried = runCatching {
                    activity.startActivity(Intent("android.settings.TETHER_SETTINGS"))
                    true
                }.getOrElse {
                    runCatching {
                        val intent = Intent().setClassName(
                            "com.android.settings",
                            "com.android.settings.TetherSettings"
                        )
                        activity.startActivity(intent)
                        true
                    }.getOrElse {
                        runCatching {
                            activity.startActivity(Intent(Settings.ACTION_WIRELESS_SETTINGS))
                            true
                        }.getOrDefault(false)
                    }
                }
                result.success(tried)
            }
            "isIgnoringBattery" -> {
                val pm = activity.getSystemService(Context.POWER_SERVICE) as PowerManager
                result.success(pm.isIgnoringBatteryOptimizations(activity.packageName))
            }
            "openBatterySettings" -> {
                val intent = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply {
                    data = Uri.parse("package:${activity.packageName}")
                }
                runCatching { activity.startActivity(intent) }
                    .onSuccess { result.success(true) }
                    .onFailure {
                        runCatching {
                            activity.startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
                        }
                        result.success(false)
                    }
            }
            "openVpnSettings" -> {
                runCatching { activity.startActivity(Intent(Settings.ACTION_VPN_SETTINGS)) }
                result.success(true)
            }
            "getInstalledApps" -> {
                val pm = activity.packageManager
                val apps = pm.getInstalledApplications(0)
                    .filter { it.packageName != activity.packageName }
                    .map { app ->
                        mapOf(
                            "packageName" to app.packageName,
                            "label" to pm.getApplicationLabel(app).toString(),
                            "isSystemApp" to ((app.flags and ApplicationInfo.FLAG_SYSTEM) != 0)
                        )
                    }
                    .sortedBy { (it["label"] as String).lowercase() }
                result.success(apps)
            }
            "requestAssistantRole" -> {
                runCatching { activity.startActivity(Intent(Settings.ACTION_VOICE_INPUT_SETTINGS)) }
                result.success(true)
            }
            "toggleMobileDataRadio" -> result.success(false)
            else -> result.notImplemented()
        }
    }

    fun onVpnPermissionResult(granted: Boolean) {
        pendingVpnResult?.success(granted)
        pendingVpnResult = null
    }

    private fun checkIsAndroidTv(): Boolean {
        val uiModeManager = activity.getSystemService(Context.UI_MODE_SERVICE) as? UiModeManager
        val isTvMode = uiModeManager?.currentModeType == Configuration.UI_MODE_TYPE_TELEVISION
        val pm = activity.packageManager
        val hasLeanback = pm.hasSystemFeature(PackageManager.FEATURE_LEANBACK)
        val hasTvType = pm.hasSystemFeature("android.hardware.type.television")
        return isTvMode || hasLeanback || hasTvType
    }

    @Suppress("DEPRECATION")
    private fun detectWifiGatewayIp(): String {
        val cm = activity.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
        val linkProps = cm?.getLinkProperties(cm.activeNetwork)
        val gwFromRoutes = linkProps?.routes
            ?.firstOrNull { it.isDefaultRoute && it.gateway is java.net.Inet4Address }
            ?.gateway?.hostAddress
        if (!gwFromRoutes.isNullOrBlank()) return gwFromRoutes

        val wm = activity.applicationContext.getSystemService(Context.WIFI_SERVICE) as? WifiManager
        val gwInt = wm?.dhcpInfo?.gateway ?: 0
        if (gwInt != 0) {
            return "${gwInt and 0xFF}.${(gwInt shr 8) and 0xFF}.${(gwInt shr 16) and 0xFF}.${(gwInt shr 24) and 0xFF}"
        }
        return ""
    }

    private fun computeHardwareId(): String {
        val raw = "${Settings.Secure.getString(activity.contentResolver, Settings.Secure.ANDROID_ID)}:${Build.MODEL}:xyz.ndika.vpn"
        val digest = MessageDigest.getInstance("SHA-256").digest(raw.toByteArray())
        return digest.take(10).joinToString("") { "%02X".format(it) }
    }

    fun dispose() {
        methodChannel.setMethodCallHandler(null)
        eventChannel.setStreamHandler(null)
        eventSink = null
    }
}
