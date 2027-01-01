package fyi.dont4get

import android.app.Activity
import android.app.Application
import android.content.ComponentName
import android.content.Intent
import android.content.IntentFilter
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34], application = Application::class)
class BankAppTest {
    private val activity = Robolectric.buildActivity(Activity::class.java).get()

    @Test
    fun opensTheInstalledApp() {
        val main = ComponentName(BankApp.PACKAGE, "${BankApp.PACKAGE}.Main")
        val packages = shadowOf(activity.packageManager)
        packages.addActivityIfNotPresent(main)
        packages.addIntentFilterForActivity(
            main,
            IntentFilter(Intent.ACTION_MAIN).apply { addCategory(Intent.CATEGORY_LAUNCHER) },
        )
        assertTrue(BankApp.open(activity))
        assertEquals(main, shadowOf(activity).nextStartedActivity.component)
    }

    @Test
    fun offersTheStoreWhenItIsMissing() {
        assertTrue(BankApp.open(activity))
        assertEquals(
            "market://details?id=${BankApp.PACKAGE}",
            shadowOf(activity).nextStartedActivity.dataString,
        )
    }
}
