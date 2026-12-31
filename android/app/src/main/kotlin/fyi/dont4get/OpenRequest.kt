package fyi.dont4get

import android.app.PendingIntent
import android.content.Context
import android.content.Intent

/** Opens the app on a given section, from a notification or the bubble. */
object OpenRequest {
    private const val EXTRA_SECTION = "open_section"

    fun intent(context: Context, section: String): Intent =
        Intent(context, MainActivity::class.java)
            .putExtra(EXTRA_SECTION, section)
            .addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP
            )

    fun pendingIntent(context: Context, section: String): PendingIntent =
        PendingIntent.getActivity(
            context,
            section.hashCode(),
            intent(context, section),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

    fun take(intent: Intent): String? =
        intent.getStringExtra(EXTRA_SECTION).also { intent.removeExtra(EXTRA_SECTION) }
}
