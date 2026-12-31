package fyi.dont4get

import android.content.Context
import org.json.JSONObject

data class LastCallRecord(
    val timestamp: Long,
    val rawHandle: String?,
    val normalized: String,
    val ruleCount: Int,
    val blocked: Boolean,
    val matchedType: String?,
    val matchedPattern: String?,
    val error: String?,
)

object CallLogStore {
    private const val PREFS = "d4g_call_log"
    private const val KEY_LAST = "last_call"
    private const val KEY_COUNT = "call_count"

    fun record(context: Context, record: LastCallRecord) {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val count = prefs.getInt(KEY_COUNT, 0) + 1
        val json = JSONObject()
            .put("timestamp", record.timestamp)
            .put("rawHandle", record.rawHandle ?: JSONObject.NULL)
            .put("normalized", record.normalized)
            .put("ruleCount", record.ruleCount)
            .put("blocked", record.blocked)
            .put("matchedType", record.matchedType ?: JSONObject.NULL)
            .put("matchedPattern", record.matchedPattern ?: JSONObject.NULL)
            .put("error", record.error ?: JSONObject.NULL)
            .put("callCount", count)
        prefs.edit()
            .putString(KEY_LAST, json.toString())
            .putInt(KEY_COUNT, count)
            .apply()
    }

    fun load(context: Context): Map<String, Any?>? {
        val raw = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getString(KEY_LAST, null) ?: return null
        return try {
            val json = JSONObject(raw)
            mapOf(
                "timestamp" to json.optLong("timestamp"),
                "rawHandle" to optNullableString(json, "rawHandle"),
                "normalized" to json.optString("normalized"),
                "ruleCount" to json.optInt("ruleCount"),
                "blocked" to json.optBoolean("blocked"),
                "matchedType" to optNullableString(json, "matchedType"),
                "matchedPattern" to optNullableString(json, "matchedPattern"),
                "error" to optNullableString(json, "error"),
                "callCount" to json.optInt("callCount"),
            )
        } catch (e: Exception) {
            null
        }
    }

    private fun optNullableString(json: JSONObject, key: String): String? {
        return if (json.isNull(key)) null else json.optString(key)
    }
}
