package nl.assistje.app

import android.content.Context
import com.android.installreferrer.api.InstallReferrerClient
import com.android.installreferrer.api.InstallReferrerStateListener
import io.flutter.plugin.common.MethodChannel

/**
 * De Play Install Referrer: de `referrer` uit de winkellink waarmee de app
 * geïnstalleerd werd (`utm_*` uit een campagnelink, of `join=<token>` van de
 * teamlinkpagina). Zie lib/core/attribution/install_referrer.dart.
 *
 * Levert de ruwe string, of null als er niets is (geen Play Store, een
 * sideload, of de dienst antwoordt niet). Nooit een fout: zonder referrer
 * werkt de app gewoon zoals op iOS.
 */
object InstallReferrer {
    fun read(context: Context, result: MethodChannel.Result) {
        val client = InstallReferrerClient.newBuilder(context).build()
        var answered = false
        fun answer(value: String?) {
            if (answered) return
            answered = true
            result.success(value)
            runCatching { client.endConnection() }
        }

        try {
            client.startConnection(object : InstallReferrerStateListener {
                override fun onInstallReferrerSetupFinished(code: Int) {
                    if (code != InstallReferrerClient.InstallReferrerResponse.OK) {
                        answer(null)
                        return
                    }
                    answer(runCatching { client.installReferrer.installReferrer }.getOrNull())
                }

                override fun onInstallReferrerServiceDisconnected() = answer(null)
            })
        } catch (e: Exception) {
            answer(null)
        }
    }
}
