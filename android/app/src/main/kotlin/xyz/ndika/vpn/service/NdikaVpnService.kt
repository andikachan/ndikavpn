package xyz.ndika.vpn.service

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Intent
import android.net.VpnService
import android.os.Build
import android.os.ParcelFileDescriptor
import androidx.core.app.NotificationCompat
import xyz.ndika.vpn.MainActivity
import xyz.ndika.vpn.R
import xyz.ndika.vpn.VpnEngineBridge

/**
 * Foreground Android VpnService scaffold for ndikavpn.
 * Connect your native TUN processor (libhev-socks5-tunnel / libtun2socks / Xray / OpenVPN3)
 * inside [startTunnelInterface] once binaries are placed in android/app/src/main/jniLibs/.
 */
class NdikaVpnService : VpnService() {

    companion object {
        const val ACTION_START = "xyz.ndika.vpn.START"
        const val ACTION_STOP = "xyz.ndika.vpn.STOP"
        private const val CHANNEL_ID = "ndikavpn_tunnel"
        private const val NOTIFICATION_ID = 1001
    }

    private var vpnInterface: ParcelFileDescriptor? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> {
                stopTunnel()
                return START_NOT_STICKY
            }
            ACTION_START -> {
                ensureChannel()
                startForeground(NOTIFICATION_ID, buildNotification("Menghubungkan..."))
                startTunnelInterface()
                return START_STICKY
            }
        }
        return START_NOT_STICKY
    }

    private fun startTunnelInterface() {
        VpnEngineBridge.emit(
            mapOf(
                "type" to "state",
                "status" to "connecting",
                "message" to "Menyiapkan antarmuka TUN..."
            )
        )
        // Intentionally reports failure until a native core processor reads/writes TUN fd.
        VpnEngineBridge.emit(
            mapOf(
                "type" to "state",
                "status" to "failed",
                "errorCode" to "CORE_BRIDGE_UNBOUND",
                "message" to "Hubungkan core native (Xray/OpenVPN3/hev-socks5-tunnel) di NdikaVpnService.kt."
            )
        )
        stopSelf()
    }

    private fun stopTunnel() {
        runCatching { vpnInterface?.close() }
        vpnInterface = null
        VpnEngineBridge.emit(
            mapOf(
                "type" to "state",
                "status" to "disconnected",
                "message" to "Tunnel dihentikan."
            )
        )
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
        stopSelf()
    }

    override fun onDestroy() {
        stopTunnel()
        super.onDestroy()
    }

    private fun ensureChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val ch = NotificationChannel(
                CHANNEL_ID,
                "ndikavpn Tunnel",
                NotificationManager.IMPORTANCE_LOW
            )
            val nm = getSystemService(NotificationManager::class.java)
            nm?.createNotificationChannel(ch)
        }
    }

    private fun buildNotification(text: String): Notification {
        val openIntent = PendingIntent.getActivity(
            this,
            0,
            Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE
        )
        val stopIntent = PendingIntent.getService(
            this,
            1,
            Intent(this, NdikaVpnService::class.java).apply { action = ACTION_STOP },
            PendingIntent.FLAG_IMMUTABLE
        )
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher_foreground)
            .setContentTitle("ndikavpn")
            .setContentText(text)
            .setContentIntent(openIntent)
            .setOngoing(true)
            .addAction(0, "Disconnect", stopIntent)
            .build()
    }
}
