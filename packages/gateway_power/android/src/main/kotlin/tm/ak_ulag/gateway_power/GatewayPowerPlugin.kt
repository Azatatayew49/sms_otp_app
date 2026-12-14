package tm.ak_ulag.gateway_power

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.net.wifi.WifiManager
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result

/**
 * Keeps an idle phone awake enough to hold the gateway's connection:
 * a partial wake lock (CPU) and a Wi-Fi lock, held between acquire() and release(),
 * plus the "don't optimise battery for this app" exemption Doze needs.
 * Registered in every engine of the app, so it works from the background service.
 */
class GatewayPowerPlugin : FlutterPlugin, MethodCallHandler {
    private lateinit var channel: MethodChannel
    private lateinit var context: Context

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, "tm.ak_ulag/gateway_power")
        channel.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
    }

    override fun onMethodCall(call: MethodCall, result: Result) {
        try {
            when (call.method) {
                "acquire" -> { acquire(context); result.success(true) }
                "release" -> { release(); result.success(true) }
                "isExempt" -> {
                    val pm = context.getSystemService(Context.POWER_SERVICE) as PowerManager
                    result.success(pm.isIgnoringBatteryOptimizations(context.packageName))
                }
                "requestExemption" -> { requestExemption(); result.success(true) }
                // "Pause app activity if unused": true when the system leaves this app alone.
                "autoRevokeExempt" -> result.success(
                    if (Build.VERSION.SDK_INT >= 30) context.packageManager.isAutoRevokeWhitelisted else true)
                "openAutoRevoke" -> { openAutoRevoke(); result.success(true) }
                // Xiaomi "Autostart": 1 allowed, 0 off, -1 can't tell (other brands).
                "autostartState" -> result.success(autostartState())
                "openAutostart" -> { openAutostart(); result.success(true) }
                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            result.error("power", e.message, null)
        }
    }

    private fun requestExemption() {
        val pm = context.getSystemService(Context.POWER_SERVICE) as PowerManager
        if (pm.isIgnoringBatteryOptimizations(context.packageName)) return
        val direct = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS)
            .setData(Uri.parse("package:" + context.packageName))
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        try {
            context.startActivity(direct)
        } catch (e: Exception) {
            context.startActivity(
                Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            )
        }
    }

    private fun launch(intent: Intent): Boolean = try {
        context.startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)); true
    } catch (e: Exception) { false }

    private fun appDetails() = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
        .setData(Uri.parse("package:" + context.packageName))

    private fun openAutoRevoke() {
        if (Build.VERSION.SDK_INT >= 30 &&
            launch(Intent(Intent.ACTION_AUTO_REVOKE_PERMISSIONS).setData(Uri.parse("package:" + context.packageName)))) return
        launch(appDetails())
    }

    /** MIUI/HyperOS keep the Autostart switch as app-op 10008; other phones answer -1. */
    private fun autostartState(): Int {
        if (!Build.MANUFACTURER.equals("xiaomi", true) && !Build.MANUFACTURER.equals("redmi", true) &&
            !Build.MANUFACTURER.equals("poco", true)) return -1
        return try {
            val ops = context.getSystemService(Context.APP_OPS_SERVICE) as android.app.AppOpsManager
            val m = ops.javaClass.getMethod("checkOpNoThrow", Int::class.javaPrimitiveType, Int::class.javaPrimitiveType, String::class.java)
            val r = m.invoke(ops, 10008, android.os.Process.myUid(), context.packageName) as Int
            if (r == 0) 1 else 0
        } catch (e: Exception) { -1 }
    }

    private fun openAutostart() {
        val xiaomi = Intent().setClassName("com.miui.securitycenter", "com.miui.permcenter.autostart.AutoStartManagementActivity")
        if (!launch(xiaomi)) launch(appDetails())
    }

    companion object {
        // Process-wide: the locks live as long as the service's process does.
        private var wake: PowerManager.WakeLock? = null
        private var wifi: WifiManager.WifiLock? = null

        @Synchronized
        fun acquire(context: Context) {
            val app = context.applicationContext
            if (wake == null) {
                val pm = app.getSystemService(Context.POWER_SERVICE) as PowerManager
                wake = pm.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "AkUlagGateway:connection").apply {
                    setReferenceCounted(false)
                }
            }
            if (wake?.isHeld != true) wake?.acquire()
            if (wifi == null) {
                val wm = app.getSystemService(Context.WIFI_SERVICE) as WifiManager
                val mode = if (Build.VERSION.SDK_INT >= 29) WifiManager.WIFI_MODE_FULL_LOW_LATENCY
                else WifiManager.WIFI_MODE_FULL_HIGH_PERF
                wifi = wm.createWifiLock(mode, "AkUlagGateway:wifi").apply { setReferenceCounted(false) }
            }
            if (wifi?.isHeld != true) wifi?.acquire()
        }

        @Synchronized
        fun release() {
            if (wake?.isHeld == true) wake?.release()
            if (wifi?.isHeld == true) wifi?.release()
        }
    }
}
