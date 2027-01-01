package fyi.dont4get

import android.app.Activity
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import android.util.Log

/** Phone settings that decide whether alarms survive closing the app. */
object BackgroundAccess {
    private const val PREFS = "d4g_background"
    private const val LATE = "late"
    private val xiaomiBrands = setOf("xiaomi", "redmi", "poco")

    /** Xiaomi stops closed apps, and their alarms, unless the user allows autostart. */
    private val needsAutostart: Boolean
        get() = Build.MANUFACTURER.lowercase() in xiaomiBrands

    fun markLate(context: Context, late: Boolean) =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit().putBoolean(LATE, late).apply()

    fun describe(context: Context): Map<String, Boolean> = mapOf(
        "needsAutostart" to needsAutostart,
        "batteryUnrestricted" to context.getSystemService(PowerManager::class.java)
            .isIgnoringBatteryOptimizations(context.packageName),
        "late" to context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getBoolean(LATE, false),
    )

    fun openAutostart(activity: Activity): Boolean = openFirst(
        activity,
        Intent().setComponent(
            ComponentName(
                "com.miui.securitycenter",
                "com.miui.permcenter.autostart.AutoStartManagementActivity",
            )
        ),
        appDetails(activity),
    )

    fun requestBattery(activity: Activity): Boolean = openFirst(
        activity,
        Intent(
            Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
            Uri.parse("package:${activity.packageName}"),
        ),
        appDetails(activity),
    )

    fun openAppDetails(activity: Activity): Boolean = openFirst(activity, appDetails(activity))

    private fun appDetails(context: Context) = Intent(
        Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
        Uri.parse("package:${context.packageName}"),
    )

    // Xiaomi moves these screens between versions, so a missing one is expected.
    private fun openFirst(activity: Activity, vararg intents: Intent): Boolean =
        intents.any { intent ->
            runCatching { activity.startActivity(intent) }
                .onFailure { Log.w("D4G", "settings screen not available", it) }
                .isSuccess
        }
}
