package fyi.dont4get

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.util.Log

/** Opens the bank's own app, or its store page when it is not installed. */
object BankApp {
    const val PACKAGE = "cl.bancochile.mi_banco"

    fun open(activity: Activity): Boolean {
        val launch = activity.packageManager.getLaunchIntentForPackage(PACKAGE)
        val candidates = listOfNotNull(
            launch,
            Intent(Intent.ACTION_VIEW, Uri.parse("market://details?id=$PACKAGE")),
            Intent(
                Intent.ACTION_VIEW,
                Uri.parse("https://play.google.com/store/apps/details?id=$PACKAGE"),
            ),
        )
        return candidates.any { intent ->
            runCatching { activity.startActivity(intent) }
                .onFailure { Log.w("D4G", "could not open the bank app", it) }
                .isSuccess
        }
    }
}
