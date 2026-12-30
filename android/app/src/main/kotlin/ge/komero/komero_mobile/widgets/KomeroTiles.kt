package ge.komero.komero_mobile.widgets

import android.annotation.SuppressLint
import android.os.Build
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService

/** Quick Settings buttons: what the Control Center ones are on iOS. */
abstract class KomeroTile(private val screen: String) : TileService() {
    override fun onStartListening() {
        // A button, not a switch: never shown as "on".
        qsTile?.apply {
            state = Tile.STATE_INACTIVE
            updateTile()
        }
    }

    override fun onClick() {
        if (isLocked) unlockAndRun(::openApp) else openApp()
    }

    @SuppressLint("StartActivityAndCollapseDeprecated")
    private fun openApp() {
        if (Build.VERSION.SDK_INT >= 34) {
            startActivityAndCollapse(KomeroWidget.openPending(this, screen))
        } else {
            @Suppress("DEPRECATION")
            startActivityAndCollapse(KomeroWidget.open(this, screen))
        }
    }
}

class ScannerTile : KomeroTile("scanner")

class SearchTile : KomeroTile("search")

class PendingOrdersTile : KomeroTile("pending")
