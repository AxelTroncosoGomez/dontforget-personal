package fyi.dont4get

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject

object RuleStore {
    private const val PREFS = "d4g_rules"
    private const val KEY = "rules"

    fun load(context: Context): List<BlockRule> {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val raw = prefs.getString(KEY, null) ?: return CallRules.defaultRules()
        return try {
            val array = JSONArray(raw)
            val rules = mutableListOf<BlockRule>()
            for (i in 0 until array.length()) {
                val obj = array.getJSONObject(i)
                val type = RuleType.fromWire(obj.optString("type"))
                val pattern = obj.optString("pattern").trim()
                if (type != null && pattern.isNotEmpty()) {
                    rules.add(BlockRule(type, pattern))
                }
            }
            rules
        } catch (e: Exception) {
            CallRules.defaultRules()
        }
    }

    fun save(context: Context, rules: List<BlockRule>) {
        val array = JSONArray()
        for (rule in rules) {
            array.put(
                JSONObject()
                    .put("type", rule.type.wire)
                    .put("pattern", rule.pattern)
            )
        }
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY, array.toString())
            .apply()
    }
}
