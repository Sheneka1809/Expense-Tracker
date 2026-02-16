package com.example.expense_tracker

import android.Manifest
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.provider.Telephony
import android.telephony.SmsMessage
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.expense_tracker.sms"
    private var smsReceiver: SmsReceiver? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "startSmsListener" -> {
                    startSmsListener()
                    result.success(null)
                }
                else -> {
                    result.notImplemented()
                }
            }
        }
    }

    private fun startSmsListener() {
        if (smsReceiver == null) {
            smsReceiver = SmsReceiver()
            registerReceiver(smsReceiver, IntentFilter("android.provider.Telephony.SMS_RECEIVED"))
        }
    }

    override fun onDestroy() {
        super.onDestroy()
        smsReceiver?.let { unregisterReceiver(it) }
    }

    inner class SmsReceiver : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            println("MainActivity: SMS Receiver triggered, action: ${intent.action}")
            if (intent.action == "android.provider.Telephony.SMS_RECEIVED") {
                val bundle = intent.extras
                if (bundle != null) {
                    val pdus = bundle.get("pdus") as Array<*>?
                    println("MainActivity: Processing ${pdus?.size ?: 0} SMS messages")
                    pdus?.forEach { pdu ->
                        val smsMessage = SmsMessage.createFromPdu(pdu as ByteArray)
                        val messageBody = smsMessage.messageBody
                        val timestamp = smsMessage.timestampMillis
                        println("MainActivity: SMS received: $messageBody")

                        // Send to Flutter
                        flutterEngine?.dartExecutor?.binaryMessenger?.let { messenger ->
                            println("MainActivity: Sending SMS to Flutter")
                            MethodChannel(messenger, CHANNEL)
                                .invokeMethod("onSmsReceived", mapOf(
                                    "body" to messageBody,
                                    "timestamp" to timestamp
                                ))
                        } ?: println("MainActivity: BinaryMessenger is null!")
                    }
                } else {
                    println("MainActivity: Bundle is null")
                }
            }
        }
    }
}
