package xyz.ndika.vpn.service

import android.content.Intent
import android.os.Build
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService
import xyz.ndika.vpn.MainActivity

class NdikaQuickTileService : TileService() {
    override fun onStartListening() {
        super.onStartListening()
        qsTile?.apply {
            state = if (NdikaVpnService.isRunning) Tile.STATE_ACTIVE else Tile.STATE_INACTIVE
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                subtitle = if (NdikaVpnService.isRunning) "Terhubung" else "Terputus"
            }
            updateTile()
        }
    }

    override fun onClick() {
        super.onClick()
        if (NdikaVpnService.isRunning) {
            startService(Intent(this, NdikaVpnService::class.java).apply {
                action = NdikaVpnService.ACTION_STOP
            })
            qsTile?.apply {
                state = Tile.STATE_INACTIVE
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    subtitle = "Terputus"
                }
                updateTile()
            }
        } else {
            val intent = Intent(this, MainActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivityAndCollapse(intent)
        }
    }
}
