package fyi.dont4get

import android.telecom.Call
import android.telecom.CallScreeningService
import android.util.Log

class CallBlockerService : CallScreeningService() {
    override fun onScreenCall(callDetails: Call.Details) {
        var blocked = false
        try {
            val handle = callDetails.handle
            val rawHandle = handle?.toString()
            val number = handle?.schemeSpecificPart
            val rules = RuleStore.load(this)
            val matched = CallRules.firstMatch(number, rules)
            blocked = matched != null
            CallLogStore.record(
                this,
                LastCallRecord(
                    timestamp = System.currentTimeMillis(),
                    rawHandle = rawHandle,
                    normalized = CallRules.normalize(number),
                    ruleCount = rules.size,
                    blocked = blocked,
                    matchedType = matched?.type?.wire,
                    matchedPattern = matched?.pattern,
                    error = null,
                )
            )
            Log.d(
                TAG,
                "onScreenCall handle=$rawHandle rules=${rules.size} blocked=$blocked matched=${matched?.pattern}"
            )
        } catch (e: Exception) {
            Log.e(TAG, "onScreenCall failed", e)
            blocked = false
            try {
                CallLogStore.record(
                    this,
                    LastCallRecord(
                        timestamp = System.currentTimeMillis(),
                        rawHandle = callDetails.handle?.toString(),
                        normalized = "",
                        ruleCount = 0,
                        blocked = false,
                        matchedType = null,
                        matchedPattern = null,
                        error = e.javaClass.simpleName,
                    )
                )
            } catch (_: Exception) {
            }
        }
        val response = CallResponse.Builder()
            .setDisallowCall(blocked)
            .setRejectCall(blocked)
            .setSkipCallLog(blocked)
            .setSkipNotification(blocked)
            .build()
        respondToCall(callDetails, response)
    }

    private companion object {
        const val TAG = "D4G"
    }
}
