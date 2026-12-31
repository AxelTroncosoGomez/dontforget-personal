package fyi.dont4get

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject

data class CallRecord(
    val timestamp: Long,
    val rawHandle: String?,
    val blocked: Boolean,
    val matchedPattern: String?,
    val failed: Boolean,
)

object CallLogStore {
    private const val PREFS = "d4g_call_log"
    private const val KEY_HISTORY = "history"
    private const val MAX_RECORDS = 50

    fun record(context: Context, record: CallRecord) {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val previous = parse(prefs.getString(KEY_HISTORY, null))
        val updated = JSONArray().put(
            JSONObject()
                .put("timestamp", record.timestamp)
                .put("rawHandle", record.rawHandle ?: JSONObject.NULL)
                .put("blocked", record.blocked)
                .put("matchedPattern", record.matchedPattern ?: JSONObject.NULL)
                .put("failed", record.failed)
        )
        for (i in 0 until minOf(previous.length(), MAX_RECORDS - 1)) {
            updated.put(previous.getJSONObject(i))
        }
        // The system may unbind and kill the process right after the call.
        prefs.edit().putString(KEY_HISTORY, updated.toString()).commit()
    }

    fun load(context: Context): List<Map<String, Any?>> {
        val raw = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getString(KEY_HISTORY, null)
        val array = parse(raw)
        return (0 until array.length()).mapNotNull { array.optJSONObject(it) }.map { json ->
            mapOf(
                "timestamp" to json.optLong("timestamp"),
                "rawHandle" to nullableString(json, "rawHandle"),
                "blocked" to json.optBoolean("blocked"),
                "matchedPattern" to nullableString(json, "matchedPattern"),
                "failed" to json.optBoolean("failed"),
            )
        }
    }

    private fun parse(raw: String?): JSONArray =
        try {
            if (raw == null) JSONArray() else JSONArray(raw)
        } catch (e: Exception) {
            JSONArray()
        }

    private fun nullableString(json: JSONObject, key: String): String? =
        if (json.isNull(key)) null else json.optString(key)
}
