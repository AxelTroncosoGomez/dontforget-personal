package fyi.dont4get

import android.app.role.RoleManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private companion object {
        const val CHANNEL = "dontforget/call_blocking"
        const val ROLE_REQUEST_CODE = 1001
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isRoleHeld" -> result.success(isRoleHeld())
                    "requestRole" -> {
                        if (isRoleHeld()) {
                            result.success(true)
                        } else {
                            val roleManager = getSystemService(RoleManager::class.java)
                            if (roleManager.isRoleAvailable(RoleManager.ROLE_CALL_SCREENING)) {
                                startActivityForResult(
                                    roleManager.createRequestRoleIntent(RoleManager.ROLE_CALL_SCREENING),
                                    ROLE_REQUEST_CODE
                                )
                            }
                            result.success(null)
                        }
                    }
                    "getRules" -> result.success(
                        RuleStore.load(this).map {
                            mapOf("type" to it.type.wire, "pattern" to it.pattern)
                        }
                    )
                    "saveRules" -> {
                        val rules = parseRules(call.arguments)
                        RuleStore.save(this, rules)
                        result.success(true)
                    }
                    "getLastCall" -> result.success(CallLogStore.load(this))
                    "testNumber" -> {
                        val number = call.arguments as? String
                        val matched = CallRules.firstMatch(number, RuleStore.load(this))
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

    private fun isRoleHeld(): Boolean {
        val roleManager = getSystemService(RoleManager::class.java)
        return roleManager.isRoleHeld(RoleManager.ROLE_CALL_SCREENING)
    }
}
