package fyi.dont4get

import android.app.AlarmManager
import android.app.Application
import android.app.NotificationManager
import android.content.Intent
import android.os.Looper
import android.provider.Settings
import android.view.View
import android.view.WindowManager
import android.widget.TextView
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.android.controller.ServiceController
import org.robolectric.annotation.Config
import org.robolectric.shadow.api.Shadow
import org.robolectric.shadows.ShadowSettings
import org.robolectric.shadows.ShadowWindowManagerImpl
import java.util.concurrent.TimeUnit

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34], application = Application::class)
class ClockServiceTest {
    private lateinit var app: Application
    private var service: ServiceController<ClockService>? = null

    @Before
    fun setUp() {
        app = RuntimeEnvironment.getApplication()
        ShadowSettings.setCanDrawOverlays(true)
        ClockStore.appVisible = true
    }

    @After
    fun tearDown() {
        service?.destroy()
        ClockStore.appVisible = false
    }

    private fun startTimer(millis: Long) {
        ClockStore.update(app) { it.startTimer(millis, ClockStore.now()) }
        val intent = shadowOf(app).nextStartedService
        assertEquals(ClockService::class.java.name, intent.component?.className)
        service = Robolectric.buildService(ClockService::class.java, intent)
            .create()
            .startCommand(0, 1)
    }

    private fun idleFor(millis: Long) =
        shadowOf(Looper.getMainLooper()).idleFor(millis, TimeUnit.MILLISECONDS)

    private fun bubble(): TextView? {
        val windows = app.getSystemService(WindowManager::class.java)
        val views: List<View> = Shadow.extract<ShadowWindowManagerImpl>(windows).views
        return views.filterIsInstance<TextView>().firstOrNull()
    }

    private fun notificationTitle(): String? =
        shadowOf(service!!.get()).lastForegroundNotification
            ?.extras?.getString("android.title")

    @Test
    fun timerRingsAndStops() {
        startTimer(5_000)
        assertNotNull(shadowOf(app.getSystemService(AlarmManager::class.java)).nextScheduledAlarm)
        assertEquals("Timer en curso", notificationTitle())

        idleFor(5_500)
        assertEquals(ClockStatus.RINGING, ClockStore.load(app).timerStatus)
        assertEquals("Termino el timer", notificationTitle())

        service!!.withIntent(Intent("fyi.dont4get.STOP_ALARM")).startCommand(0, 2)
        assertEquals(ClockStatus.IDLE, ClockStore.load(app).timerStatus)
        assertTrue(shadowOf(service!!.get()).isStoppedBySelf)
    }

    @Test
    fun bubbleShowsOnlyWhileMinimized() {
        startTimer(65_000)
        idleFor(300)
        assertNull(bubble())

        ClockStore.appVisible = false
        idleFor(900)
        assertEquals("1:04", bubble()?.text.toString())

        ClockStore.appVisible = true
        idleFor(300)
        assertNull(bubble())
    }

    @Test
    fun bubbleNeedsPermission() {
        ShadowSettings.setCanDrawOverlays(false)
        ClockStore.appVisible = false
        startTimer(60_000)
        idleFor(500)
        assertNull(bubble())
    }

    @Test
    fun alarmReceiverRingsWhenTheServiceIsGone() {
        ClockStore.update(app) { it.startTimer(100, ClockStore.now()) }
        shadowOf(app).clearStartedServices()
        ClockAlarmReceiver().onReceive(app, Intent())
        assertEquals(ClockStatus.RINGING, ClockStore.load(app).timerStatus)
        assertNotNull(shadowOf(app).nextStartedService)
    }

    @Test
    fun rebootResetsARunningTimer() {
        ClockStore.update(app) { it.startTimer(60_000, ClockStore.now()) }
        Settings.Global.putInt(app.contentResolver, Settings.Global.BOOT_COUNT, 7)
        val state = ClockStore.load(app)
        assertEquals(ClockStatus.IDLE, state.timerStatus)
        assertEquals(60_000, state.timerTotal)
    }

    @Test
    fun ongoingChannelsExist() {
        startTimer(60_000)
        val manager = app.getSystemService(NotificationManager::class.java)
        assertEquals(2, manager.notificationChannels.size)
    }
}
