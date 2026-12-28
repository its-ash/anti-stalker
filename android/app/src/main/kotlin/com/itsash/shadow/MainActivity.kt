package com.itsash.shadow

import android.bluetooth.BluetoothManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.net.wifi.WifiManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.Settings
import android.view.WindowManager
import com.itsash.snoop.MagnetStreamHandler
import com.itsash.snoop.NetInfoReader
import com.itsash.snoop.NsdBrowser
import com.itsash.snoop.ToneGenerator
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.net.InetAddress
import java.util.concurrent.Executors

/**
 * Unified native host for Anti Stalker:
 * - Tracker anti-stalking channels (`com.itsash.shadow/control`, `com.itsash.shadow/scan`)
 * - Hidden spy camera sweep channels (`com.itsash.snoop/device`, `com.itsash.snoop/field`, `com.itsash.snoop/net`)
 */
class MainActivity : FlutterActivity() {

    private val ui = Handler(Looper.getMainLooper())
    private var pendingPermissions: MethodChannel.Result? = null
    private var scanTick: Runnable? = null
    private var scanner: BleScanner? = null
    private var scanSession: ScanSession? = null

    private val tone = ToneGenerator()
    private val io = Executors.newFixedThreadPool(32)
    private var multicastLock: WifiManager.MulticastLock? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        ShadowState.init(this)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        val prefs = ShadowPrefs(this)

        MethodChannel(messenger, "com.itsash.shadow/control").setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "getConfig" -> result.success(mapOf("protection" to prefs.protection, "running" to ProtectionService.running))
                    "setProtection" -> {
                        val on = call.argument<Boolean>("value") ?: false
                        if (on && !Perms.bluetooth(this)) {
                            result.error("permission", "Bluetooth permission is needed.", null)
                        } else {
                            prefs.protection = on
                            ProtectionService.sync(this)
                            result.success(null)
                        }
                    }
                    "status" -> result.success(status())
                    "requestPermissions" -> {
                        val missing = Perms.toRequest(this)
                        if (missing.isEmpty() || pendingPermissions != null) {
                            result.success(status())
                        } else {
                            pendingPermissions = result
                            requestPermissions(missing, REQUEST_PERMISSIONS)
                        }
                    }
                    "openPermission" -> {
                        openPermission(call.argument<String>("name"))
                        result.success(null)
                    }
                    "alerts" -> result.success(ShadowState.alertMaps())
                    "ignore" -> {
                        val ids = call.argument<List<String>>("ids") ?: emptyList()
                        ShadowState.ignore(ids)
                        scanSession?.ignore(ids.toSet())
                        result.success(null)
                    }
                    "ignoredCount" -> result.success(ShadowState.ignoredCount())
                    "clearIgnored" -> {
                        ShadowState.clearIgnored()
                        result.success(null)
                    }
                    "clearData" -> {
                        ShadowState.clearAll(call.argument<Boolean>("includeIgnored") ?: false)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Throwable) {
                result.error("failed", e.message, null)
            }
        }

        EventChannel(messenger, "com.itsash.shadow/scan").setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                val seconds = ((arguments as? Map<*, *>)?.get("seconds") as? Number)?.toInt() ?: 90
                startScan(seconds.coerceIn(10, 600), events)
            }

            override fun onCancel(arguments: Any?) = stopScan()
        })

        MethodChannel(messenger, "$SNOOP_CHANNEL/device").setMethodCallHandler { call, result ->
            when (call.method) {
                "keepScreenOn" -> {
                    val on = call.arguments as? Boolean ?: false
                    if (on) {
                        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    } else {
                        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    }
                    result.success(null)
                }
                "vibrate" -> {
                    vibrate((call.arguments as? Number)?.toLong() ?: 30L)
                    result.success(null)
                }
                "setTone" -> {
                    val args = call.arguments as? List<*>
                    val freq = (args?.getOrNull(0) as? Number)?.toDouble() ?: 0.0
                    val period = (args?.getOrNull(1) as? Number)?.toInt() ?: 0
                    tone.set(freq, period)
                    result.success(null)
                }
                "stopTone" -> {
                    tone.stop()
                    result.success(null)
                }
                "sdkInt" -> result.success(Build.VERSION.SDK_INT)
                else -> result.notImplemented()
            }
        }

        EventChannel(messenger, "$SNOOP_CHANNEL/field")
            .setStreamHandler(MagnetStreamHandler(applicationContext))

        MethodChannel(messenger, "$SNOOP_CHANNEL/net").setMethodCallHandler { call, result ->
            when (call.method) {
                "networkInfo" -> io.execute {
                    val m = try { NetInfoReader.read(this)?.toMap() } catch (_: Exception) { null }
                    runOnUiThread { result.success(m) }
                }
                "multicast" -> {
                    setMulticast(call.arguments as? Boolean ?: false)
                    result.success(null)
                }
                "ping" -> {
                    val ip = call.argument<String>("ip")
                    val timeout = call.argument<Int>("timeout") ?: 400
                    io.execute {
                        var ms = -1.0
                        try {
                            val t0 = System.nanoTime()
                            if (InetAddress.getByName(ip).isReachable(timeout)) {
                                ms = (System.nanoTime() - t0) / 1_000_000.0
                            }
                        } catch (_: Exception) {
                        }
                        runOnUiThread { result.success(ms) }
                    }
                }
                "nsd" -> {
                    val types = call.argument<List<String>>("types") ?: emptyList()
                    val duration = (call.argument<Int>("duration") ?: 5000).toLong()
                    NsdBrowser(this).browse(types, duration) { hits -> result.success(hits) }
                }
                "arp" -> io.execute {
                    val m = readArpTable()
                    runOnUiThread { result.success(m) }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun startScan(seconds: Int, events: EventChannel.EventSink) {
        stopScan()
        if (!Perms.bluetooth(this)) {
            events.error("scan_failed", "permission", null)
            return
        }
        val session = ScanSession(ShadowState.ignoredIds())
        scanSession = session
        val sc = BleScanner(this)
        scanner = sc
        val ok = sc.start(emptyList(), lowLatency = true) { addr, adv, rssi ->
            session.add(addr, adv, rssi, System.currentTimeMillis())
        }
        if (!ok) {
            scanner = null
            scanSession = null
            events.error("scan_failed", "bluetooth_off", null)
            return
        }
        val begin = System.currentTimeMillis()
        val total = seconds * 1000L
        val tick = object : Runnable {
            override fun run() {
                val now = System.currentTimeMillis()
                val done = now - begin >= total
                if (done) {
                    sc.stop()
                    scanSession = null
                }
                events.success(
                    mapOf(
                        "elapsedMs" to minOf(now - begin, total),
                        "totalMs" to total,
                        "done" to done,
                        "devices" to session.snapshot().map {
                            mapOf(
                                "id" to it.id,
                                "address" to it.address,
                                "type" to it.type.wire,
                                "label" to it.type.label,
                                "certain" to it.type.certain,
                                "rssi" to it.rssi,
                                "avgRssi" to it.avgRssi,
                                "count" to it.count,
                                "ageMs" to (now - it.lastSeenMs),
                            )
                        },
                    ),
                )
                if (!done) ui.postDelayed(this, 1000) else scanTick = null
            }
        }
        scanTick = tick
        tick.run()
    }

    private fun stopScan() {
        scanTick?.let { ui.removeCallbacks(it) }
        scanTick = null
        scanner?.stop()
        scanner = null
        scanSession = null
    }

    private fun readArpTable(): Map<String, String> {
        val out = HashMap<String, String>()
        try {
            File("/proc/net/arp").readLines().drop(1).forEach { line ->
                val p = line.trim().split(Regex("\\s+"))
                if (p.size >= 4) {
                    val mac = p[3].uppercase()
                    if (mac != "00:00:00:00:00:00" && mac.length == 17) out[p[0]] = mac
                }
            }
        } catch (_: Exception) {
        }
        return out
    }

    @Suppress("DEPRECATION")
    private fun setMulticast(on: Boolean) {
        try {
            if (on) {
                if (multicastLock == null) {
                    val wm = applicationContext.getSystemService(WIFI_SERVICE) as WifiManager
                    multicastLock = wm.createMulticastLock("snoop").apply { setReferenceCounted(false) }
                }
                multicastLock?.acquire()
            } else {
                multicastLock?.release()
            }
        } catch (_: Exception) {
        }
    }

    @Suppress("DEPRECATION")
    private fun vibrate(ms: Long) {
        val vibrator: Vibrator? = if (Build.VERSION.SDK_INT >= 31) {
            (getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager)?.defaultVibrator
        } else {
            getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
        }
        if (vibrator == null || !vibrator.hasVibrator()) return
        vibrator.vibrate(VibrationEffect.createOneShot(ms.coerceIn(5, 500), VibrationEffect.DEFAULT_AMPLITUDE))
    }

    override fun onPause() {
        tone.stop()
        super.onPause()
    }

    override fun onDestroy() {
        stopScan()
        tone.stop()
        io.shutdownNow()
        setMulticast(false)
        super.onDestroy()
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQUEST_PERMISSIONS) {
            pendingPermissions?.success(status())
            pendingPermissions = null
        }
    }

    private fun status(): Map<String, Any?> {
        val adapter = getSystemService(BluetoothManager::class.java)?.adapter
        val power = getSystemService(PowerManager::class.java)
        return mapOf(
            "bluetoothSupported" to (adapter != null && packageManager.hasSystemFeature("android.hardware.bluetooth_le")),
            "bluetoothOn" to (adapter?.isEnabled == true),
            "bluetoothPermission" to Perms.bluetooth(this),
            "locationPermission" to Perms.location(this),
            "notifications" to Perms.notifications(this),
            "batteryOptimizationsIgnored" to power.isIgnoringBatteryOptimizations(packageName),
        )
    }

    private fun openPermission(name: String?) {
        when (name) {
            "app" -> startActivity(
                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName")),
            )
            "bluetooth" -> startActivity(Intent(Settings.ACTION_BLUETOOTH_SETTINGS))
            "battery" -> {
                @Suppress("BatteryLife")
                startActivity(Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, Uri.parse("package:$packageName")))
            }
        }
    }

    companion object {
        private const val REQUEST_PERMISSIONS = 42
        private const val SNOOP_CHANNEL = "com.itsash.snoop"
    }
}
