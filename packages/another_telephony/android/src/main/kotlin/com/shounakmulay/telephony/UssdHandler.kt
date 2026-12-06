package com.shounakmulay.telephony

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.telephony.ServiceState
import android.telephony.SmsManager
import android.telephony.SubscriptionManager
import android.telephony.TelephonyManager
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Ak Ulag addition:
 *  - sendUssd: runs a USSD code (e.g. a balance check) without the dialer and returns
 *    the network's text reply, on the SIM given as sub_id (else the SMS SIM).
 *  - listSims: the active SIMs as [{id, slot, name, carrier}] (needs READ_PHONE_STATE).
 *  - cellular: can the SMS SIM (sub_id, else the default) reach the mobile network now?
 *    {ok, problem: '' | airplane | no_sim | sim_locked | sim_error | no_service, signal, operator}.
 *    Wi-Fi keeps the phone connected to the server even when the SIM can't send.
 * Registered on every engine, so it also works from a background service isolate.
 */
class UssdHandler(private val context: Context) : MethodChannel.MethodCallHandler {

  override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
    when (call.method) {
      "sendUssd" -> sendUssd(call, result)
      "listSims" -> listSims(result)
      "cellular" -> cellular(call, result)
      else -> result.notImplemented()
    }
  }

  private fun listSims(result: MethodChannel.Result) {
    if (ContextCompat.checkSelfPermission(context, Manifest.permission.READ_PHONE_STATE)
      != PackageManager.PERMISSION_GRANTED
    ) {
      result.error("PERMISSION", "Phone permission is not granted", null)
      return
    }
    try {
      val manager = context.getSystemService(SubscriptionManager::class.java)
      val sims = manager?.activeSubscriptionInfoList.orEmpty().map {
        mapOf(
          "id" to it.subscriptionId,
          "slot" to it.simSlotIndex,
          "name" to (it.displayName?.toString() ?: ""),
          "carrier" to (it.carrierName?.toString() ?: ""),
        )
      }
      result.success(sims)
    } catch (e: SecurityException) {
      result.error("PERMISSION", e.message ?: "Not allowed to read SIMs", null)
    }
  }

  private fun cellular(call: MethodCall, result: MethodChannel.Result) {
    try {
      val airplane = Settings.Global.getInt(context.contentResolver, Settings.Global.AIRPLANE_MODE_ON, 0) != 0
      var tm = context.getSystemService(TelephonyManager::class.java)
      if (tm == null) {
        result.success(mapOf("ok" to false, "problem" to "sim_error"))
        return
      }
      val chosen = call.argument<Int>("sub_id") ?: -1
      val subId = if (chosen >= 0) chosen else SmsManager.getDefaultSmsSubscriptionId()
      if (subId != SubscriptionManager.INVALID_SUBSCRIPTION_ID && Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
        tm = tm.createForSubscriptionId(subId)
      }
      val sim = tm.simState
      // The registration state; some Android versions want location access for it,
      // then the operator code (empty when not registered) stands in.
      var service: Int? = null
      try {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) service = tm.serviceState?.state
      } catch (e: SecurityException) {
      }
      var signal: Int? = null
      try {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) signal = tm.signalStrength?.level
      } catch (e: Exception) {
      }
      val operator = tm.networkOperator ?: ""
      val problem = when {
        airplane -> "airplane"
        sim == TelephonyManager.SIM_STATE_ABSENT -> "no_sim"
        sim == TelephonyManager.SIM_STATE_PIN_REQUIRED || sim == TelephonyManager.SIM_STATE_PUK_REQUIRED ||
          sim == TelephonyManager.SIM_STATE_NETWORK_LOCKED -> "sim_locked"
        sim != TelephonyManager.SIM_STATE_READY -> "sim_error"
        service != null && service != ServiceState.STATE_IN_SERVICE -> "no_service"
        service == null && operator.isEmpty() -> "no_service"
        else -> ""
      }
      result.success(mapOf("ok" to problem.isEmpty(), "problem" to problem, "signal" to signal, "operator" to operator))
    } catch (e: Exception) {
      result.error("CELLULAR", e.message ?: "Could not read the mobile network state", null)
    }
  }

  private fun sendUssd(call: MethodCall, result: MethodChannel.Result) {
    val code = call.argument<String>("code")
    if (code.isNullOrBlank()) {
      result.error("ILLEGAL_ARGUMENT", "USSD code is missing", null)
      return
    }
    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
      result.error("UNSUPPORTED", "USSD needs Android 8 or newer", null)
      return
    }
    if (ContextCompat.checkSelfPermission(context, Manifest.permission.CALL_PHONE)
      != PackageManager.PERMISSION_GRANTED
    ) {
      result.error("PERMISSION", "Phone (call) permission is not granted", null)
      return
    }
    try {
      var telephony = context.getSystemService(TelephonyManager::class.java)
      if (telephony == null) {
        result.error("UNAVAILABLE", "No telephony service", null)
        return
      }
      val chosen = call.argument<Int>("sub_id") ?: -1
      val subId = if (chosen >= 0) chosen else SmsManager.getDefaultSmsSubscriptionId()
      if (subId != SubscriptionManager.INVALID_SUBSCRIPTION_ID) {
        telephony = telephony.createForSubscriptionId(subId)
      }
      var answered = false
      telephony.sendUssdRequest(code, object : TelephonyManager.UssdResponseCallback() {
        override fun onReceiveUssdResponse(tm: TelephonyManager, request: String, response: CharSequence) {
          if (answered) return
          answered = true
          result.success(response.toString())
        }

        override fun onReceiveUssdResponseFailed(tm: TelephonyManager, request: String, failureCode: Int) {
          if (answered) return
          answered = true
          result.error("USSD_FAILED", "The network did not answer the USSD request (code $failureCode)", null)
        }
      }, Handler(Looper.getMainLooper()))
    } catch (e: SecurityException) {
      result.error("PERMISSION", e.message ?: "Not allowed to run USSD", null)
    } catch (e: RuntimeException) {
      result.error("USSD_FAILED", e.message ?: "USSD request failed", null)
    }
  }
}
