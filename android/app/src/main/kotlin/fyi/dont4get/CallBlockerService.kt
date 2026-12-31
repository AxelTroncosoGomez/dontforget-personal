package fyi.dont4get

import android.telecom.Call
import android.telecom.CallScreeningService
import android.util.Log

class CallBlockerService : CallScreeningService() {
    override fun onScreenCall(callDetails: Call.Details) {
        // Android also reports outgoing calls here.
        if (callDetails.callDirection != Call.Details.DIRECTION_INCOMING) {
            return
        }
        var matched: BlockRule? = null
        var failed = false
        try {
            matched = CallRules.firstMatch(
                callDetails.handle?.schemeSpecificPart,
                RuleStore.load(this),
            )
        } catch (e: Exception) {
            failed = true
            Log.e(TAG, "onScreenCall failed", e)
        }
        val blocked = matched != null
        respondToCall(
            callDetails,
            CallResponse.Builder()
                .setDisallowCall(blocked)
                .setRejectCall(blocked)
                .setSkipCallLog(blocked)
                .setSkipNotification(blocked)
                .build()
        )
        try {
            CallLogStore.record(
                this,
                CallRecord(
                    timestamp = System.currentTimeMillis(),
                    rawHandle = callDetails.handle?.schemeSpecificPart,
                    blocked = blocked,
                    matchedPattern = matched?.pattern,
                    failed = failed,
                )
            )
        } catch (e: Exception) {
            Log.e(TAG, "could not store the call record", e)
        }
    }

    private companion object {
        const val TAG = "D4G"
    }
}
