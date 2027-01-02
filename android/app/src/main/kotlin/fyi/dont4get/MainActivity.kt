package fyi.dont4get

import android.Manifest
import android.app.NotificationManager
import android.app.role.RoleManager
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.util.Log
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugins.webviewflutter.WebViewFlutterAndroidExternalApi
import kotlin.concurrent.thread

class MainActivity : FlutterActivity() {
    private companion object {
        const val CALLS_CHANNEL = "dontforget/call_blocking"
        const val RECEIPTS_CHANNEL = "dontforget/receipts"
        const val CLOCK_CHANNEL = "dontforget/clock"
        const val NOTIFICATIONS_CHANNEL = "dontforget/notifications"
        const val APPS_CHANNEL = "dontforget/apps"
        const val ROLE_REQUEST_CODE = 1001
        const val RECEIPT_REQUEST_CODE = 1002
        const val NOTIFICATIONS_REQUEST_CODE = 1003
        const val TAG = "D4G"
    }

    private var pendingReceipt: MethodChannel.Result? = null
    private var clockListener: (() -> Unit)? = null
    private var remindersListener: (() -> Unit)? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        MethodChannel(messenger, CALLS_CHANNEL).setMethodCallHandler(::onCallsMethod)
        val receipts = MethodChannel(messenger, RECEIPTS_CHANNEL)
        receipts.setMethodCallHandler { call, result ->
            if (call.method == "watchDownloads") {
                val id = (call.arguments as Number).toLong()
                // Replaces the default listener, which would load the file as a page.
                val web = WebViewFlutterAndroidExternalApi.getWebView(flutterEngine, id)
                web?.setDownloadListener { url, agent, _, _, _ ->
                    receipts.invokeMethod(
                        "download",
                        mapOf("url" to url, "agent" to agent, "page" to web.url),
                    )
                }
                result.success(null)
            } else {
                onReceiptsMethod(call, result)
            }
        }
        MethodChannel(messenger, APPS_CHANNEL).setMethodCallHandler { call, result ->
            if (call.method == "openBank") {
                result.success(BankApp.open(this))
            } else {
                result.notImplemented()
            }
        }
        val clock = MethodChannel(messenger, CLOCK_CHANNEL)
        clock.setMethodCallHandler(::onClockMethod)
        val listener = { clock.invokeMethod("changed", null) }
        clockListener = listener
        ClockStore.onChanged = listener
        val notifications = MethodChannel(messenger, NOTIFICATIONS_CHANNEL)
        notifications.setMethodCallHandler(::onNotificationsMethod)
        val reminders = { notifications.invokeMethod("changed", null) }
        remindersListener = reminders
        Reminders.onChanged = reminders
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        if (ClockStore.onChanged === clockListener) {
            ClockStore.onChanged = null
        }
        if (Reminders.onChanged === remindersListener) {
            Reminders.onChanged = null
        }
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onStart() {
        super.onStart()
        ClockStore.appVisible = true
    }

    override fun onStop() {
        ClockStore.appVisible = false
        super.onStop()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
    }

    @Deprecated("FlutterActivity still relies on this callback")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != RECEIPT_REQUEST_CODE) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val result = pendingReceipt ?: return
        pendingReceipt = null
        val uri = data?.data
        if (resultCode != RESULT_OK || uri == null) {
            result.success(null)
            return
        }
        inBackground(result) { ReceiptFiles.import(applicationContext, uri) }
    }

    private fun inBackground(result: MethodChannel.Result, work: () -> Any) {
        thread {
            val outcome = runCatching(work)
            runOnUiThread {
                outcome.fold(
                    onSuccess = { result.success(it) },
                    onFailure = {
                        Log.e(TAG, "receipt operation failed", it)
                        result.error("receipt_failed", null, null)
                    },
                )
            }
        }
    }

    private fun onCallsMethod(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "isRoleHeld" -> result.success(isRoleHeld())
            "requestRole" -> {
                val roleManager = getSystemService(RoleManager::class.java)
                if (!isRoleHeld() && roleManager.isRoleAvailable(RoleManager.ROLE_CALL_SCREENING)) {
                    startActivityForResult(
                        roleManager.createRequestRoleIntent(RoleManager.ROLE_CALL_SCREENING),
                        ROLE_REQUEST_CODE
                    )
                }
                result.success(null)
            }
            "getRules" -> result.success(
                RuleStore.load(this).map {
                    mapOf("type" to it.type.wire, "pattern" to it.pattern)
                }
            )
            "saveRules" -> {
                RuleStore.save(this, parseRules(call.arguments))
                result.success(true)
            }
            "getHistory" -> result.success(CallLogStore.load(this))
            "testNumber" -> {
                val matched = CallRules.firstMatch(call.arguments as? String, RuleStore.load(this))
                result.success(
                    mapOf(
                        "blocked" to (matched != null),
                        "matchedType" to matched?.type?.wire,
                        "matchedPattern" to matched?.pattern
                    )
                )
            }
            else -> result.notImplemented()
        }
    }

    private fun onReceiptsMethod(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "pick" -> {
                pendingReceipt?.success(null)
                pendingReceipt = result
                try {
                    startActivityForResult(ReceiptFiles.pickIntent(), RECEIPT_REQUEST_CODE)
                } catch (e: Exception) {
                    Log.e(TAG, "could not open the file picker", e)
                    pendingReceipt = null
                    result.error("picker_unavailable", null, null)
                }
            }
            "save" -> {
                val bytes = call.argument<ByteArray>("bytes")!!
                val title = call.argument<String>("title")!!
                inBackground(result) { ReceiptFiles.save(applicationContext, bytes, title) }
            }
            "download" -> {
                val url = call.argument<String>("url")!!
                val agent = call.argument<String>("agent")
                val page = call.argument<String>("page")
                val title = call.argument<String>("title")!!
                inBackground(result) {
                    ReceiptFiles.download(applicationContext, url, agent, page, title)
                }
            }
            "describe" -> {
                val name = call.arguments as String
                inBackground(result) { ReceiptFiles.describe(applicationContext, name) }
            }
            "renderPage" -> {
                val name = call.argument<String>("file")!!
                val page = call.argument<Int>("page")!!
                val width = call.argument<Int>("width")!!
                inBackground(result) {
                    ReceiptFiles.renderPage(applicationContext, name, page, width)
                }
            }
            "open" -> result.success(ReceiptFiles.open(this, call.arguments as String))
            "delete" -> {
                ReceiptFiles.delete(this, call.arguments as String)
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private fun onClockMethod(call: MethodCall, result: MethodChannel.Result) {
        val now = ClockStore.now()
        when (call.method) {
            "getState" -> result.success(clockMap(ClockStore.load(this)))
            "startTimer" -> {
                val total = (call.arguments as Number).toLong()
                updateClock(result) { it.startTimer(total, now) }
            }
            "pauseTimer" -> updateClock(result) { it.pauseTimer(now) }
            "resumeTimer" -> updateClock(result) { it.resumeTimer(now) }
            "resetTimer" -> updateClock(result) { it.resetTimer() }
            "startStopwatch" -> updateClock(result) { it.startStopwatch(now) }
            "pauseStopwatch" -> updateClock(result) { it.pauseStopwatch(now) }
            "resetStopwatch" -> updateClock(result) { it.resetStopwatch() }
            "requestNotifications" -> {
                requestNotifications()
                result.success(null)
            }
            "requestBubble" -> {
                startActivity(
                    Intent(
                        Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                        Uri.parse("package:$packageName"),
                    )
                )
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private fun onNotificationsMethod(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "sync" -> {
                Reminders.sync(applicationContext, fromApp = true)
                result.success(null)
            }
            "areEnabled" -> result.success(
                getSystemService(NotificationManager::class.java).areNotificationsEnabled()
            )
            "request" -> {
                requestNotifications()
                result.success(null)
            }
            "background" -> result.success(BackgroundAccess.describe(applicationContext))
            "openAutostart" -> result.success(BackgroundAccess.openAutostart(this))
            "requestBattery" -> result.success(BackgroundAccess.requestBattery(this))
            "openAppDetails" -> result.success(BackgroundAccess.openAppDetails(this))
            "clearLate" -> {
                BackgroundAccess.markLate(applicationContext, false)
                result.success(null)
            }
            "openSettings" -> {
                startActivity(
                    Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                        .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                )
                result.success(null)
            }
            "takeOpenRequest" -> result.success(OpenRequest.take(intent))
            else -> result.notImplemented()
        }
    }

    private fun requestNotifications() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            requestPermissions(
                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                NOTIFICATIONS_REQUEST_CODE,
            )
        }
    }

    private fun updateClock(result: MethodChannel.Result, change: (ClockState) -> ClockState) {
        result.success(clockMap(ClockStore.update(applicationContext, change)))
    }

    private fun clockMap(state: ClockState): Map<String, Any> {
        val now = ClockStore.now()
        return mapOf(
            "timerStatus" to state.timerStatus.name,
            "timerTotal" to state.timerTotal,
            "timerRemaining" to state.remaining(now),
            "stopwatchStatus" to state.stopwatchStatus.name,
            "stopwatchElapsed" to state.elapsed(now),
            "canShowBubble" to Settings.canDrawOverlays(this),
        )
    }

    private fun parseRules(arguments: Any?): List<BlockRule> {
        val items = arguments as? List<*> ?: return emptyList()
        return items.mapNotNull { item ->
            val map = item as? Map<*, *> ?: return@mapNotNull null
            val type = RuleType.fromWire(map["type"] as? String) ?: return@mapNotNull null
            val pattern = (map["pattern"] as? String)?.trim().orEmpty()
            if (pattern.isEmpty()) null else BlockRule(type, pattern)
        }
    }

    private fun isRoleHeld(): Boolean =
        getSystemService(RoleManager::class.java).isRoleHeld(RoleManager.ROLE_CALL_SCREENING)
}
