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
    fun remindersUseAnAlarmThatBatterySavingCannotDelay() {
        val alarms = app.getSystemService(AlarmManager::class.java)
        sync("2026-12-19T09:00")
        assertNull(alarms.nextAlarmClock)
        sql("INSERT INTO reminders VALUES (1, 'Dentista', '2026-12-20T09:00:00', 'none', 20, 'pending', NULL)")
        sync("2026-12-19T09:00")
        val at = alarms.nextAlarmClock!!.triggerTime
        assertEquals(nextAlarm(), LocalDateTime.ofInstant(java.time.Instant.ofEpochMilli(at), ZoneId.systemDefault()))
    }

    private fun upgradeDatabase() {
        sql("CREATE TABLE todos (id INTEGER PRIMARY KEY, title TEXT, completed INTEGER, " +
            "updated_at INTEGER, started INTEGER, priority TEXT, reminded_at INTEGER)")
        sql("CREATE TABLE expenses (id INTEGER PRIMARY KEY, date TEXT)")
        sql("CREATE TABLE expense_items (expense_id INTEGER, cost INTEGER)")
        sql("PRAGMA user_version = 4")
    }

    private fun addTask(id: Int, title: String, changed: String, priority: String = "high") =
        sql("INSERT INTO todos VALUES ($id, '$title', 0, " +
            "${Digest.millis(LocalDateTime.parse(changed))}, 0, '$priority', NULL)")

    private fun text(title: String): String? =
        app.getSystemService(NotificationManager::class.java).activeNotifications
            .map { it.notification.extras }
            .firstOrNull { it.getString("android.title") == title }
            ?.getCharSequence("android.bigText")?.toString()

    @Test
    fun theDailySummaryTellsWhatIsPending() {
        upgradeDatabase()
        addTask(1, "Comprar pan", "2026-12-20T09:00", "normal")
        sql("INSERT INTO reminders VALUES (1, 'Dentista', '2026-12-21T18:00:00', 'none', 21, 'pending', NULL)")
        sql("INSERT INTO expenses VALUES (1, '2026-12-20'), (2, '2026-12-21'), (3, '2026-12-19')")
        sql("INSERT INTO expense_items VALUES (1, 45000), (1, 200), (2, 7), (3, 9)")
        sync("2026-12-20T12:00")
        assertEquals(LocalDateTime.parse("2026-12-21T09:00"), nextAlarm())
        sync("2026-12-21T09:00")
        assertEquals(
            "1 recordatorio hoy\n1 tarea por hacer\n2 pagos pendientes\nCompras de ayer: $45 200",
            text("Resumen del dia"),
        )
    }

    @Test
    fun theWeeklySummaryGoesOutOnMondays() {
        upgradeDatabase()
        sql("INSERT INTO settings VALUES ('summary', 'weekly'), ('stale_tasks', 'off'), ('bill_alerts', 'off')")
        sync("2026-12-16T12:00")
        assertEquals(LocalDateTime.parse("2026-12-21T09:00"), nextAlarm())
        sync("2026-12-18T09:00")
        assertEquals(emptyList<String>(), shown())
        sync("2026-12-21T09:00")
        assertEquals(listOf("Resumen de la semana"), shown())
    }

    @Test
    fun billsPastTheirDueDateAreOverdueInTheSummary() {
        upgradeDatabase()
        sql("INSERT INTO settings VALUES ('bill_alerts', 'off')")
        sync("2027-01-02T08:00")
        sync("2027-01-02T09:00")
        assertEquals("2 pagos atrasados\n3 pagos pendientes", text("Resumen del dia"))
    }

    @Test
    fun subscriptionsAskToConfirmInsteadOfBeingOverdue() {
        upgradeDatabase()
        sql("ALTER TABLE bills ADD COLUMN kind TEXT NOT NULL DEFAULT 'account'")
        sql("ALTER TABLE bills ADD COLUMN charge_day INTEGER NOT NULL DEFAULT 1")
        sql("UPDATE bills SET kind = 'subscription', charge_day = 31 WHERE name = 'Spotify'")
        sql("UPDATE bills SET active = 0 WHERE name = 'Karate'")
        sql("PRAGMA user_version = 5")
        sync("2026-12-30T12:00")
        sync("2026-12-31T10:00")
        assertEquals("1 pago pendiente\n1 cobro por confirmar", text("Resumen del dia"))
        assertEquals(listOf("Arriendo", "Resumen del dia"), shown())
        sql("INSERT INTO bill_payments VALUES (2, '2026-12', 1)")
        sync("2027-01-02T10:00")
        assertEquals("1 pago atrasado\n1 pago pendiente", text("Resumen del dia"))
    }

    @Test
    fun asksOnceAWeekAboutForgottenTasks() {
        upgradeDatabase()
        sql("INSERT INTO settings VALUES ('summary', 'off'), ('bill_alerts', 'off')")
        addTask(1, "Renovar carnet", "2026-12-10T09:00")
        addTask(2, "Reciente", "2026-12-19T09:00")
        addTask(3, "Sin apuro", "2026-12-01T09:00", "normal")
        sync("2026-12-19T12:00")
        sync("2026-12-20T09:00")
        assertEquals(listOf("¿Sigue pendiente?"), shown())
        assertEquals("Renovar carnet", text("¿Sigue pendiente?"))
        Reminders.keepTask(app, 1)
        sync("2026-12-21T09:00")
        assertEquals(emptyList<String>(), shown())
        sync("2026-12-27T09:00")
        Reminders.completeTask(app, 1)
        assertEquals("1", value("SELECT completed FROM todos WHERE id = 1"))
        assertEquals("Reciente", text("¿Sigue pendiente?"))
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
