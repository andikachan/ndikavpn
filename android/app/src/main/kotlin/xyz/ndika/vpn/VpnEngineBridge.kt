package xyz.ndika.vpn

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.net.Uri
import android.net.VpnService
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import xyz.ndika.vpn.service.NdikaVpnService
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

        @Volatile
        private var eventSink: EventChannel.EventSink? = null

        fun emit(payload: Map<String, Any?>) {
            eventSink?.success(payload)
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
    }

    override fun onCancel(arguments: Any?) {
        eventSink = null
    }

    /**
     * Checks whether native tunnel core shared libraries are bundled in nativeLibraryDir.
     * Returns false honestly if no engine binary has been attached yet.
     */
    private fun hasNativeCore(): Boolean {
        val dir = File(activity.applicationInfo.nativeLibraryDir)
        val candidates = listOf(
            "libaio.so",
            "libxray.so",
            "libv2ray.so",
            "libhev-socks5-tunnel.so",
            "libtun2socks.so",
            "liblitevpn.so"
        )
        return candidates.any { File(dir, it).exists() }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "isEngineAvailable" -> result.success(hasNativeCore())
            "getHardwareId" -> result.success(computeHardwareId())
            "prepareVpn" -> {
                if (!hasNativeCore()) {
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
                if (!hasNativeCore()) {
                    result.success(
                        mapOf(
                            "ok" to false,
                            "code" to "ENGINE_NOT_ATTACHED",
                            "message" to "Native tunnel core (.so/.aar) belum dipasang di android/app/src/main/jniLibs/."
                        )
                    )
                    return
                }
                val startIntent = Intent(activity, NdikaVpnService::class.java).apply {
                    action = NdikaVpnService.ACTION_START
                }
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    activity.startForegroundService(startIntent)
                } else {
                    activity.startService(startIntent)
                }
                result.success(
                    mapOf(
                        "ok" to true,
                        "code" to "STARTING",
                        "message" to "NdikaVpnService dimulai."
                    )
                )
            }
            "stopTunnel" -> {
                val stopIntent = Intent(activity, NdikaVpnService::class.java).apply {
                    action = NdikaVpnService.ACTION_STOP
                }
                activity.startService(stopIntent)
                result.success(true)
            }
            "setShareNet" -> {
                result.success(false)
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
            "toggleMobileDataRadio" -> {
                // Non-root devices delegate to user-configured Assistant / Root helper.
                result.success(false)
            }
            else -> result.notImplemented()
        }
    }

    fun onVpnPermissionResult(granted: Boolean) {
        pendingVpnResult?.success(granted)
        pendingVpnResult = null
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
