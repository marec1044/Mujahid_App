package com.example.mujahid

import android.Manifest
import android.app.AlarmManager
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.ContactsContract
import android.provider.Settings
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.android.FlutterActivity
import io.flutter.plugin.common.MethodChannel
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import java.util.TimeZone

class MainActivity : FlutterActivity() {
    private var pendingContactResult: MethodChannel.Result? = null
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var pendingExactAlarmResult: MethodChannel.Result? = null
    private var waitingForExactAlarmSettings = false
    private lateinit var localChannel: MethodChannel

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.example.mujahid/fajr_timezone",
        ).setMethodCallHandler { call, result ->
            if (call.method == "getLocalTimezone") {
                result.success(TimeZone.getDefault().id)
            } else {
                result.notImplemented()
            }
        }

        localChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.example.mujahid/fajr_local",
        )
        localChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "pickContact" -> pickContact(result)
                "requestCallPermissions" -> requestCallPermission(result)
                "canScheduleExactAlarms" -> result.success(canScheduleExactAlarms())
                "requestExactAlarmAccess" -> requestExactAlarmAccess(result)
                "scheduleCalls" -> {
                    try {
                        val args = call.arguments as Map<*, *>
                        FajrCallAlarmStore.scheduleList(this, args)
                        result.success(null)
                    } catch (error: Exception) {
                        result.error("schedule_failed", error.message, null)
                    }
                }
                "cancelCalls" -> {
                    val listId = (call.arguments as Map<*, *>) ["listId"] as? String
                    if (listId == null) result.error("invalid_list", "Missing list id", null)
                    else {
                        FajrCallAlarmStore.cancelList(this, listId)
                        result.success(null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun pickContact(result: MethodChannel.Result) {
        if (pendingContactResult != null) {
            result.error("picker_busy", "Contact picker is already open", null)
            return
        }
        pendingContactResult = result
        val intent = Intent(Intent.ACTION_PICK, ContactsContract.CommonDataKinds.Phone.CONTENT_URI)
        try {
            startActivityForResult(intent, CONTACT_PICK_REQUEST)
        } catch (error: Exception) {
            pendingContactResult = null
            result.error("picker_unavailable", error.message, null)
        }
    }

    private fun requestCallPermission(result: MethodChannel.Result) {
        val permissions = arrayOf(Manifest.permission.CALL_PHONE, Manifest.permission.READ_PHONE_STATE)
        if (permissions.all { ContextCompat.checkSelfPermission(this, it) == PackageManager.PERMISSION_GRANTED }) {
            result.success(true)
            return
        }
        pendingPermissionResult = result
        ActivityCompat.requestPermissions(this, permissions, CALL_PERMISSION_REQUEST)
    }

    private fun canScheduleExactAlarms(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return true
        return (getSystemService(ALARM_SERVICE) as AlarmManager).canScheduleExactAlarms()
    }

    private fun requestExactAlarmAccess(result: MethodChannel.Result) {
        if (canScheduleExactAlarms()) {
            result.success(true)
            return
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            try {
                pendingExactAlarmResult = result
                waitingForExactAlarmSettings = true
                startActivity(Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, Uri.parse("package:$packageName")))
            } catch (_: Exception) {
                pendingExactAlarmResult = null
                waitingForExactAlarmSettings = false
                result.success(false)
                return
            }
            return
        }
        result.success(false)
    }

    override fun onResume() {
        super.onResume()
        if (waitingForExactAlarmSettings) {
            waitingForExactAlarmSettings = false
            pendingExactAlarmResult?.success(canScheduleExactAlarms())
            pendingExactAlarmResult = null
        }
    }

    @Deprecated("Deprecated by Android but retained for picker compatibility")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != CONTACT_PICK_REQUEST) return
        val pending = pendingContactResult ?: return
        pendingContactResult = null
        if (resultCode != RESULT_OK || data?.data == null) {
            pending.success(null)
            return
        }
        try {
            val uri = data.data!!
            contentResolver.query(
                uri,
                arrayOf(ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME, ContactsContract.CommonDataKinds.Phone.NUMBER),
                null,
                null,
                null,
            )?.use { cursor ->
                if (!cursor.moveToFirst()) {
                    pending.success(null)
                    return
                }
                pending.success(mapOf(
                    "name" to cursor.getString(0).orEmpty(),
                    "phone" to cursor.getString(1).orEmpty(),
                ))
            } ?: pending.success(null)
        } catch (error: Exception) {
            pending.error("contact_read_failed", error.message, null)
        }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != CALL_PERMISSION_REQUEST) return
        pendingPermissionResult?.success(
            grantResults.size == 2 && grantResults.all { it == PackageManager.PERMISSION_GRANTED },
        )
        pendingPermissionResult = null
    }

    companion object {
        private const val CONTACT_PICK_REQUEST = 8801
        private const val CALL_PERMISSION_REQUEST = 8802
    }
}
