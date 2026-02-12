package com.spamfinder.sms_spam_detector

import android.Manifest
import android.content.pm.PackageManager
import android.database.Cursor
import android.net.Uri
import android.provider.Telephony
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity: FlutterActivity() {
    private val CHANNEL = "com.spamfinder.sms/sms"
    private val SMS_PERMISSION_CODE = 100

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "getMessages" -> {
                    if (checkSmsPermission()) {
                        val messages = readSmsMessages(0L)
                        result.success(messages)
                    } else {
                        result.error("PERMISSION_DENIED", "SMS permission not granted", null)
                    }
                }
                "getMessagesSince" -> {
                    val since = (call.arguments as? Number)?.toLong() ?: 0L
                    if (checkSmsPermission()) {
                        val messages = readSmsMessages(since)
                        result.success(messages)
                    } else {
                        result.error("PERMISSION_DENIED", "SMS permission not granted", null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun checkSmsPermission(): Boolean {
        return ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.READ_SMS
        ) == PackageManager.PERMISSION_GRANTED
    }

    private fun readSmsMessages(sinceDate: Long): List<Map<String, String>> {
        val messages = mutableListOf<Map<String, String>>()
        
        try {
            val selection = if (sinceDate > 0) "${Telephony.Sms.Inbox.DATE} > ?" else null
            val selectionArgs = if (sinceDate > 0) arrayOf(sinceDate.toString()) else null

            val cursor: Cursor? = contentResolver.query(
                Telephony.Sms.Inbox.CONTENT_URI,
                arrayOf(
                    Telephony.Sms.Inbox.ADDRESS,
                    Telephony.Sms.Inbox.BODY,
                    Telephony.Sms.Inbox.DATE
                ),
                selection,
                selectionArgs,
                "${Telephony.Sms.Inbox.DATE} DESC LIMIT 100"
            )

            cursor?.use {
                val addressIndex = it.getColumnIndex(Telephony.Sms.Inbox.ADDRESS)
                val bodyIndex = it.getColumnIndex(Telephony.Sms.Inbox.BODY)
                val dateIndex = it.getColumnIndex(Telephony.Sms.Inbox.DATE)
                
                while (it.moveToNext()) {
                    val address = if (addressIndex >= 0) it.getString(addressIndex) else "Unknown"
                    val body = if (bodyIndex >= 0) it.getString(bodyIndex) else ""
                    val date = if (dateIndex >= 0) it.getString(dateIndex) else "0"
                    
                    messages.add(mapOf(
                        "address" to (address ?: "Unknown"),
                        "body" to (body ?: ""),
                        "date" to (date ?: "0")
                    ))
                }
            }
        } catch (e: Exception) {
            e.printStackTrace()
        }

        return messages
    }
}
