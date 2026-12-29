package app.calculatorspace.calculator_messenger

import android.content.Context
import android.content.Intent
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlin.math.sqrt

class MainActivity : FlutterFragmentActivity(), SensorEventListener {
    private var pinKdf: PinKdfChannel? = null
    private var mediaPicker: MediaPickerHandoff? = null
    private var privacyChannel: MethodChannel? = null

    // Shake-to-lock detection
    private var sensorManager: SensorManager? = null
    private var accelerometer: Sensor? = null
    private var shakeToLockEnabled = true
    private var lastShakeTime: Long = 0
    private var shakeCount = 0

    override fun onCreate(savedInstanceState: Bundle?) {
        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        super.onCreate(savedInstanceState)
        sensorManager = getSystemService(Context.SENSOR_SERVICE) as? SensorManager
        accelerometer = sensorManager?.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        mediaPicker?.close()
        mediaPicker = MediaPickerHandoff(this, flutterEngine.dartExecutor.binaryMessenger)
        pinKdf?.close()
        pinKdf = PinKdfChannel(flutterEngine.dartExecutor.binaryMessenger)

        val privacy = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "calculator_messenger/privacy")
        privacyChannel = privacy
        privacy.setMethodCallHandler { call, result ->
            when (call.method) {
                "secure" -> {
                    window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    result.success(null)
                }
                "setShakeToLock" -> {
                    shakeToLockEnabled = call.arguments as? Boolean ?: true
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    // Accelerometer Shake Detection
    override fun onSensorChanged(event: SensorEvent?) {
        if (!shakeToLockEnabled || event?.sensor?.type != Sensor.TYPE_ACCELEROMETER) return
        val x = event.values[0]
        val y = event.values[1]
        val z = event.values[2]
        val gX = x / SensorManager.GRAVITY_EARTH
        val gY = y / SensorManager.GRAVITY_EARTH
        val gZ = z / SensorManager.GRAVITY_EARTH
        val gForce = sqrt((gX * gX + gY * gY + gZ * gZ).toDouble()).toFloat()

        if (gForce > 2.5f) {
            val now = System.currentTimeMillis()
            if (lastShakeTime + 500 > now) {
                shakeCount++
                if (shakeCount >= 2) {
                    shakeCount = 0
                    lastShakeTime = now
                    runOnUiThread {
                        privacyChannel?.invokeMethod("quickLock", null)
                    }
                }
            } else {
                shakeCount = 1
                lastShakeTime = now
            }
        }
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}

    @Suppress("DEPRECATION")
    override fun startActivityForResult(intent: Intent, requestCode: Int, options: Bundle?) {
        mediaPicker?.launching(intent, requestCode)
        super.startActivityForResult(intent, requestCode, options)
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        mediaPicker?.result(requestCode)
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun onResume() {
        super.onResume()
        mediaPicker?.resumed()
        accelerometer?.let {
            sensorManager?.registerListener(this, it, SensorManager.SENSOR_DELAY_UI)
        }
    }

    override fun onPause() {
        mediaPicker?.paused()
        sensorManager?.unregisterListener(this)
        super.onPause()
    }

    override fun onStop() { mediaPicker?.stopped(); super.onStop() }
    override fun onUserLeaveHint() { mediaPicker?.invalidate(); super.onUserLeaveHint() }
    override fun onNewIntent(intent: Intent) { mediaPicker?.invalidate(); super.onNewIntent(intent) }

    override fun onDestroy() {
        sensorManager?.unregisterListener(this)
        mediaPicker?.close()
        mediaPicker = null
        pinKdf?.close()
        pinKdf = null
        super.onDestroy()
    }
}
