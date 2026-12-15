package nl.assistje.app

import android.content.ActivityNotFoundException
import android.content.Intent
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
                    // "Open je mail" op het codescherm (lib/core/auth/mail_app_launcher.dart).
                    "openMailApp" -> result.success(openMailApp())
                    else -> result.notImplemented()
                }
            }
    }

    /**
     * Opent de mail-app op de inbox (geen nieuw bericht). Staan er meerdere,
     * dan laat Android kiezen. `false` als er geen mail-app is.
     */
    private fun openMailApp(): Boolean = try {
        startActivity(
            Intent.makeMainSelectorActivity(Intent.ACTION_MAIN, Intent.CATEGORY_APP_EMAIL)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
        )
        true
    } catch (e: ActivityNotFoundException) {
        false
    }

    override fun onStop() {
        super.onStop()
        // Op de achtergrond: nu kan het app-icoon wisselen (AppIconChannel).
        appIcon?.applyPending()
    }
}
