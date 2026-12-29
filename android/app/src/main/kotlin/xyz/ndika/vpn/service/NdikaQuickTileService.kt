package xyz.ndika.vpn.service

import android.content.Intent
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService
import xyz.ndika.vpn.MainActivity

class NdikaQuickTileService : TileService() {
    override fun onClick() {
        super.onClick()
        val intent = Intent(this, MainActivity::class.java).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        startActivityAndCollapse(intent)
        qsTile?.apply {
            state = Tile.STATE_INACTIVE
            updateTile()
        }
    }
}
