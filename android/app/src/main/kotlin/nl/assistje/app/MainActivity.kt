package nl.assistje.app

import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var appIcon: AppIconChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        appIcon = AppIconChannel(this).also {
            it.register(flutterEngine.dartExecutor.binaryMessenger)
        }
        // Android-versie voor de pushvraag (lib/core/push/firebase_push_messaging.dart):
        // pas vanaf 13 (SDK 33) kan de app om meldingen vragen.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nl.assistje.app/device")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "sdkInt" -> result.success(Build.VERSION.SDK_INT)
                    // Herkomst en teamlink uit de winkellink (lib/core/attribution).
                    "installReferrer" -> InstallReferrer.read(applicationContext, result)
                    else -> result.notImplemented()
                }
            }
    }

    override fun onStop() {
        super.onStop()
        // Op de achtergrond: nu kan het app-icoon wisselen (AppIconChannel).
        appIcon?.applyPending()
    }
}
