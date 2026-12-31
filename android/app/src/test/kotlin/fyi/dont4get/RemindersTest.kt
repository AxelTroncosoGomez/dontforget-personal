package fyi.dont4get

import android.app.AlarmManager
import android.app.Application
import android.app.NotificationManager
import android.content.Intent
import android.database.sqlite.SQLiteDatabase
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import java.time.LocalDateTime
import java.time.ZoneId

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34], application = Application::class)
class RemindersTest {
    private lateinit var app: Application

    @Before
    fun setUp() {
        app = RuntimeEnvironment.getApplication()
        val file = app.getDatabasePath("d4g.db")
        file.parentFile?.mkdirs()
        SQLiteDatabase.openOrCreateDatabase(file, null).use { db ->
            listOf(
                "CREATE TABLE settings (key TEXT PRIMARY KEY, value TEXT NOT NULL)",
                "CREATE TABLE bills (id INTEGER PRIMARY KEY, name TEXT, since TEXT, active INTEGER)",
                "CREATE TABLE bill_payments (bill_id INTEGER, month TEXT, paid INTEGER, " +
                    "PRIMARY KEY (bill_id, month))",
                "CREATE TABLE reminders (id INTEGER PRIMARY KEY, text TEXT, due TEXT, " +
                    "repeat TEXT, day INTEGER, state TEXT, snoozed_until TEXT)",
                "INSERT INTO bills VALUES (1, 'Arriendo', '2026-12', 1), " +
                    "(2, 'Spotify', '2026-12', 1), (3, 'Karate', '2027-01', 1), " +
                    "(4, 'Antiguo', '2026-12', 0)",
            ).forEach(db::execSQL)
            db.version = 3
        }
    }

    private fun sql(statement: String) =
        SQLiteDatabase.openDatabase(app.getDatabasePath("d4g.db").path, null, 0)
            .use { it.execSQL(statement) }

    private fun value(query: String): String? =
        SQLiteDatabase.openDatabase(app.getDatabasePath("d4g.db").path, null, 0)
            .use { db -> db.rawQuery(query, null).use { it.moveToFirst(); it.getString(0) } }

    private fun shown(): List<String> =
        app.getSystemService(NotificationManager::class.java).activeNotifications
            .map { it.notification.extras }
            .map {
                val title = it.getString("android.title")!!
                if (title == "Recordatorio") it.getString("android.text")!! else title
            }
            .sorted()

    private fun nextAlarm(): LocalDateTime {
        val at = shadowOf(app.getSystemService(AlarmManager::class.java))
            .peekNextScheduledAlarm()!!.triggerAtTime
        return LocalDateTime.ofInstant(java.time.Instant.ofEpochMilli(at), ZoneId.systemDefault())
    }

    private fun sync(at: String) = Reminders.sync(app, LocalDateTime.parse(at))

    @Test
    fun remindsOnceAndKeepsTheNextAlarm() {
        sql("INSERT INTO reminders VALUES (1, 'Dentista', '2026-12-20T09:00:00', 'none', 20, 'pending', NULL)")
        sync("2026-12-19T09:00")
        assertEquals(emptyList<String>(), shown())
        assertEquals(LocalDateTime.parse("2026-12-20T09:00"), nextAlarm())
        sync("2026-12-20T09:00")
        assertEquals(listOf("Dentista"), shown())
        assertEquals("fired", value("SELECT state FROM reminders"))
        assertEquals(LocalDateTime.parse("2026-12-31T10:00"), nextAlarm())
    }

    @Test
    fun repeatingReminderMovesForward() {
        sql("INSERT INTO reminders VALUES (1, 'Agua', '2026-12-20T09:00:00', 'daily', 20, 'pending', NULL)")
        sync("2026-12-20T09:00")
        assertEquals(listOf("Agua"), shown())
        assertEquals("2026-12-21T09:00:00", value("SELECT due FROM reminders"))
        Reminders.complete(app, 1)
        assertEquals("pending", value("SELECT state FROM reminders"))
    }

    @Test
    fun snoozeRemindsAgain() {
        sql("INSERT INTO reminders VALUES (1, 'Horno', '2026-12-20T09:00:00', 'none', 20, 'pending', NULL)")
        sync("2026-12-20T09:00")
        Reminders.snooze(app, 1, LocalDateTime.parse("2026-12-20T09:01"))
        assertEquals(emptyList<String>(), shown())
        assertEquals(LocalDateTime.parse("2026-12-20T09:11"), nextAlarm())
        sync("2026-12-20T09:11")
        assertEquals(listOf("Horno"), shown())
        assertNull(value("SELECT snoozed_until FROM reminders"))
    }

    @Test
    fun billsAlertUntilPaid() {
        sync("2026-12-30T12:00")
        sync("2026-12-31T10:00")
        assertEquals(listOf("Arriendo", "Spotify"), shown())
        sql("INSERT INTO bill_payments VALUES (1, '2026-12', 1)")
        sync("2026-12-31T11:00")
        assertEquals(listOf("Spotify"), shown())
        app.getSystemService(NotificationManager::class.java).cancelAll()
        sync("2026-12-31T12:00")
        assertEquals(emptyList<String>(), shown())
        sync("2027-01-02T10:00")
        assertEquals(listOf("Spotify"), shown())
    }

    @Test
    fun billAlertsCanBeTurnedOff() {
        sql("INSERT INTO settings VALUES ('bill_alerts', 'off')")
        sync("2026-12-30T12:00")
        sync("2026-12-31T10:00")
        assertEquals(emptyList<String>(), shown())
    }

    @Test
    fun receiverRestoresTheAlarmAfterReboot() {
        sql("INSERT INTO reminders VALUES (1, 'Lejano', '2999-01-01T09:00:00', 'none', 1, 'pending', NULL)")
        sql("INSERT INTO settings VALUES ('bill_alerts', 'off')")
        ReminderReceiver().onReceive(app, Intent(Intent.ACTION_BOOT_COMPLETED))
        assertEquals(LocalDateTime.parse("2999-01-01T09:00"), nextAlarm())
    }

    @Test
    fun reschedulingRemovesTheOldNotification() {
        sql("INSERT INTO reminders VALUES (1, 'Dentista', '2026-12-20T09:00:00', 'none', 20, 'pending', NULL)")
        sync("2026-12-20T09:00")
        sql("UPDATE reminders SET due = '2026-12-22T09:00:00', state = 'pending'")
        sync("2026-12-20T09:05")
        assertEquals(emptyList<String>(), shown())
        assertEquals(LocalDateTime.parse("2026-12-22T09:00"), nextAlarm())
    }

    @Test
    fun aFailedReadKeepsTheDatabaseAndRetries() {
        sql("DROP TABLE reminders")
        sync("2026-12-20T09:00")
        assertEquals(LocalDateTime.parse("2026-12-20T09:05"), nextAlarm())
        assertEquals("4", value("SELECT COUNT(*) FROM bills"))
    }
}
