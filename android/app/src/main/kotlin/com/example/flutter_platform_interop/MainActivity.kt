package com.example.flutter_platform_interop

import android.app.AlertDialog
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.BatteryManager
import android.os.Handler
import android.os.Looper
import androidx.biometric.BiometricManager
import androidx.biometric.BiometricPrompt
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.BasicMessageChannel
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StringCodec
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlin.coroutines.resume

class MainActivity : FlutterFragmentActivity(), BiometricApi {

    companion object {
        private const val BATTERY_CHANNEL = "com.app/battery"
        private const val CHARGING_EVENT_CHANNEL = "com.app/charging_status"
        private const val CHAT_MESSAGE_CHANNEL = "com.app/chat"
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private var chatChannel: BasicMessageChannel<String>? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        // 1. MethodChannel (One-Time Request -> Response)
        MethodChannel(messenger, BATTERY_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "getBatteryLevel" -> {
                    val batteryLevel = readBatteryLevel()
                    if (batteryLevel >= 0) {
                        result.success(batteryLevel)
                    } else {
                        result.error("UNAVAILABLE", "Battery level not available.", null)
                    }
                }
                else -> result.notImplemented()
            }
        }

        // 2. EventChannel (Continuous Stream: Native -> Dart)
        EventChannel(messenger, CHARGING_EVENT_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                private var receiver: BroadcastReceiver? = null
                private var eventSink: EventChannel.EventSink? = null
                private var tickCount = 0

                private val heartbeatRunnable = object : Runnable {
                    override fun run() {
                        tickCount++
                        eventSink?.success(formatChargingStatus(readBatteryIntent(), tickCount))
                        mainHandler.postDelayed(this, 2000L)
                    }
                }

                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                    tickCount = 0

                    val batteryReceiver = object : BroadcastReceiver() {
                        override fun onReceive(context: Context, intent: Intent) {
                            tickCount++
                            eventSink?.success(formatChargingStatus(intent, tickCount))
                        }
                    }
                    receiver = batteryReceiver
                    registerReceiver(batteryReceiver, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
                    mainHandler.postDelayed(heartbeatRunnable, 2000L)
                }

                override fun onCancel(arguments: Any?) {
                    mainHandler.removeCallbacks(heartbeatRunnable)
                    receiver?.let {
                        try {
                            unregisterReceiver(it)
                        } catch (_: IllegalArgumentException) {
                            // Already unregistered
                        }
                    }
                    receiver = null
                    eventSink = null
                }
            }
        )

        // 3. BasicMessageChannel (Bi-Directional Custom Messages)
        chatChannel = BasicMessageChannel(messenger, CHAT_MESSAGE_CHANNEL, StringCodec.INSTANCE).apply {
            setMessageHandler { message, reply ->
                val incoming = message ?: ""
                val timestamp = currentTimeString()
                reply.reply("Native ACK: \"$incoming\" [$timestamp]")

                // Demonstrate Native -> Dart bi-directional push shortly after
                mainHandler.postDelayed({
                    send("Native Push -> Dart: Received \"$incoming\" cleanly!") { dartAck ->
                        // Optional Dart reply received on native side
                        android.util.Log.d("BasicMessageChannel", "Dart replied: $dartAck")
                    }
                }, 400L)
            }
        }

        // 4. Pigeon (Compile-Time Type-Safe Channel)
        BiometricApi.setUp(messenger, this)
    }

    override suspend fun authenticate(reason: String): Boolean {
        val authenticators =
            BiometricManager.Authenticators.BIOMETRIC_WEAK or
                BiometricManager.Authenticators.DEVICE_CREDENTIAL
        val canAuth = BiometricManager.from(this).canAuthenticate(authenticators)

        return if (canAuth == BiometricManager.BIOMETRIC_SUCCESS) {
            showRealBiometricPrompt(reason, authenticators)
        } else {
            showEmulatorFallbackDialog(reason)
        }
    }

    private suspend fun showRealBiometricPrompt(
        reason: String,
        authenticators: Int
    ): Boolean = suspendCancellableCoroutine { continuation ->
        val executor = ContextCompat.getMainExecutor(this)
        val prompt = BiometricPrompt(
            this,
            executor,
            object : BiometricPrompt.AuthenticationCallback() {
                override fun onAuthenticationSucceeded(result: BiometricPrompt.AuthenticationResult) {
                    if (continuation.isActive) {
                        continuation.resume(true)
                    }
                }

                override fun onAuthenticationError(errorCode: Int, errString: CharSequence) {
                    if (continuation.isActive) {
                        continuation.resume(false)
                    }
                }
            }
        )

        val promptInfo = BiometricPrompt.PromptInfo.Builder()
            .setTitle("Biometric Authentication")
            .setSubtitle(reason)
            .setAllowedAuthenticators(authenticators)
            .build()

        mainHandler.post { prompt.authenticate(promptInfo) }
    }

    private suspend fun showEmulatorFallbackDialog(reason: String): Boolean =
        suspendCancellableCoroutine { continuation ->
            mainHandler.post {
                val dialog = AlertDialog.Builder(this)
                    .setTitle("Native Biometric Prompt")
                    .setMessage(
                        "Reason: $reason\n\nNo biometric/screen lock enrolled on this device. Choose a simulated native result:"
                    )
                    .setPositiveButton("Authenticate") { _, _ ->
                        if (continuation.isActive) continuation.resume(true)
                    }
                    .setNegativeButton("Cancel") { _, _ ->
                        if (continuation.isActive) continuation.resume(false)
                    }
                    .setOnCancelListener {
                        if (continuation.isActive) continuation.resume(false)
                    }
                    .create()

                continuation.invokeOnCancellation { dialog.dismiss() }
                dialog.show()
            }
        }

    private fun readBatteryLevel(): Int {
        val batteryManager = getSystemService(Context.BATTERY_SERVICE) as BatteryManager
        val level = batteryManager.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)
        if (level in 0..100) {
            return level
        }
        val intent = readBatteryIntent() ?: return -1
        val rawLevel = intent.getIntExtra(BatteryManager.EXTRA_LEVEL, -1)
        val scale = intent.getIntExtra(BatteryManager.EXTRA_SCALE, -1)
        return if (rawLevel >= 0 && scale > 0) (rawLevel * 100) / scale else -1
    }

    private fun readBatteryIntent(): Intent? =
        registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))

    private fun formatChargingStatus(intent: Intent?, eventNumber: Int): String {
        if (intent == null) {
            return "Unknown • Event #$eventNumber (${currentTimeString()})"
        }
        val status = intent.getIntExtra(BatteryManager.EXTRA_STATUS, -1)
        val plugged = intent.getIntExtra(BatteryManager.EXTRA_PLUGGED, -1)
        val level = readBatteryLevel()

        val stateLabel = when (status) {
            BatteryManager.BATTERY_STATUS_CHARGING -> {
                val source = when (plugged) {
                    BatteryManager.BATTERY_PLUGGED_AC -> "AC"
                    BatteryManager.BATTERY_PLUGGED_USB -> "USB"
                    BatteryManager.BATTERY_PLUGGED_WIRELESS -> "Wireless"
                    else -> "Power"
                }
                "Charging ($source)"
            }
            BatteryManager.BATTERY_STATUS_FULL -> "Full"
            BatteryManager.BATTERY_STATUS_DISCHARGING -> "Discharging"
            BatteryManager.BATTERY_STATUS_NOT_CHARGING -> "Not Charging"
            else -> "Unknown"
        }

        val batteryText = if (level >= 0) "$level%" else "--%"
        return "$stateLabel • $batteryText • #$eventNumber (${currentTimeString()})"
    }

    private fun currentTimeString(): String =
        SimpleDateFormat("HH:mm:ss", Locale.getDefault()).format(Date())
}
