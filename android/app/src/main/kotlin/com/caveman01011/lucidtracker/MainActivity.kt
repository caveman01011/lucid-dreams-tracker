package com.caveman01011.lucidtracker

import android.content.Intent
import androidx.core.content.ContextCompat
import com.caveman01011.lucidtracker.realitycheck.RealityCheckChannel
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "start" -> {
                        // Must start while the app is in the foreground (Android 14 rule).
                        ContextCompat.startForegroundService(
                            this@MainActivity,
                            Intent(this@MainActivity, RecordingService::class.java),
                        )
                        result.success(null)
                    }
                    "stop" -> {
                        stopService(Intent(this@MainActivity, RecordingService::class.java))
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }
        handleStopIntent(intent)
        RealityCheckChannel.register(this, flutterEngine.dartExecutor.binaryMessenger)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        handleStopIntent(intent)
    }

    /** The notification's Stop action reopens the activity with this action. */
    private fun handleStopIntent(intent: Intent?) {
        if (intent?.action == RecordingService.ACTION_STOP) {
            channel?.invokeMethod("stopRequested", null)
        }
    }

    companion object {
        const val CHANNEL = "lucidtracker/recording"
    }
}
