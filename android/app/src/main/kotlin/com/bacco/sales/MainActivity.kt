package com.bacco.sales

import android.content.Context
import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        // Lock maximum display refresh rate to 60Hz to save battery & prevent overheating
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            try {
                val wm = getSystemService(Context.WINDOW_SERVICE) as? WindowManager
                val display = wm?.defaultDisplay
                if (display != null) {
                    val modes = display.supportedModes
                    val mode60Hz = modes.firstOrNull { it.refreshRate in 59.0..61.0 }
                    mode60Hz?.let { mode ->
                        val params = window.attributes
                        params.preferredDisplayModeId = mode.modeId
                        window.attributes = params
                    }
                }
            } catch (_: Throwable) {}
        }
    }
}
