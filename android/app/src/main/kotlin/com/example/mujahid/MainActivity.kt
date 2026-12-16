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
import android.provider.Settings.Secure
import android.app.NotificationManager
import android.content.ComponentName
import android.util.Log
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.android.FlutterActivity
import io.flutter.plugin.common.MethodChannel
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import java.util.TimeZone

class MainActivity : FlutterActivity() {
    private var pendingContactResult: MethodChannel.Result? = null
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var pendingExactAlarmResult: MethodChannel.Result? = null
    private var pendingMusicPermissionResult: MethodChannel.Result? = null
    private var waitingForExactAlarmSettings = false
    private lateinit var localChannel: MethodChannel
    private var musicChannel: MethodChannel? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        saveMusicAction(intent)
    }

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

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            ROUTINE_NOTIFICATION_CHANNEL,
        ).setMethodCallHandler { call, result ->
            Log.i(TAG, "MethodChannel invoked: $ROUTINE_NOTIFICATION_CHANNEL#${call.method}")
            when (call.method) {
                "areNotificationsEnabled" -> {
                    val enabled = NotificationManagerCompat.from(this).areNotificationsEnabled()
                    Log.i(TAG, "areNotificationsEnabled result: $enabled (sdk=${Build.VERSION.SDK_INT})")
                    result.success(enabled)
                }
                "getAndroidSdkInt" -> {
                    Log.i(TAG, "getAndroidSdkInt result: ${Build.VERSION.SDK_INT}")
                    result.success(Build.VERSION.SDK_INT)
                }
                "openAppNotificationSettings" -> openRoutineNotificationSettings(result)
                else -> result.notImplemented()
            }
        }

        musicChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.example.mujahid/music_detection",
        )
        musicChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "getStatus" -> result.success(musicDetectionStatus())
                "beginSetup" -> {
                    musicPrefs().edit().putBoolean("setup_pending", true).apply()
                    result.success(null)
                }
                "requestNotificationPermission" -> requestMusicNotificationPermission(result)
                "openNotificationAccessSettings" -> openNotificationAccessSettings(result)
                "setMonitoringEnabled" -> setMusicMonitoring(call.arguments == true, result)
                "selectSurah" -> {
                    val number = (call.arguments as? Number)?.toInt()
                    if (number == null || number !in 1..114) {
                        result.error("invalid_surah", "Surah number must be 1 to 114", null)
                    } else {
                        musicPrefs().edit().putInt("selected_surah", number).apply()
                        result.success(null)
                    }
                }
                "playSurah" -> playOfflineSurah(call.arguments, result)
                "consumePendingAction" -> {
                    val prefs = getSharedPreferences(ACTION_PREFS, MODE_PRIVATE)
                    val action = prefs.getString(KEY_PENDING_ACTION, null)
                    prefs.edit().remove(KEY_PENDING_ACTION).apply()
                    result.success(action)
                }
                "clearPendingAction" -> {
                    getSharedPreferences(ACTION_PREFS, MODE_PRIVATE).edit()
                        .remove(KEY_PENDING_ACTION)
                        .apply()
                    result.success(null)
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
        Log.i(TAG, "MainActivity onResume")
        if (waitingForExactAlarmSettings) {
            waitingForExactAlarmSettings = false
            pendingExactAlarmResult?.success(canScheduleExactAlarms())
            pendingExactAlarmResult = null
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        saveMusicAction(intent)
    }

    private fun musicPrefs() = getSharedPreferences(MUSIC_PREFS, MODE_PRIVATE)

    private fun musicDetectionStatus(): Map<String, Any> {
        val selected = musicPrefs().getInt("selected_surah", 1)
        return mapOf(
            "hasNotificationAccess" to hasNotificationListenerAccess(),
            "notificationsAllowed" to (Build.VERSION.SDK_INT < 33 ||
                ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED),
            "monitoringEnabled" to musicPrefs().getBoolean("monitoring_enabled", false),
            "setupPending" to musicPrefs().getBoolean("setup_pending", false),
            "selectedSurah" to selected,
            "availableSurahs" to QuranAudioFiles.availableSurahs(this).toList(),
        )
    }

    private fun hasNotificationListenerAccess(): Boolean {
        val enabled = Secure.getString(contentResolver, "enabled_notification_listeners") ?: return false
        val expected = ComponentName(this, MusicDetectionListener::class.java)
        return enabled.split(':').any { ComponentName.unflattenFromString(it) == expected }
    }

    private fun requestMusicNotificationPermission(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < 33 ||
            ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
        ) {
            result.success(true)
            return
        }
        if (pendingMusicPermissionResult != null) {
            result.error("permission_busy", "Notification permission request is already open", null)
            return
        }
        pendingMusicPermissionResult = result
        ActivityCompat.requestPermissions(
            this,
            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
            MUSIC_NOTIFICATION_PERMISSION_REQUEST,
        )
    }

    private fun openNotificationAccessSettings(result: MethodChannel.Result) {
        try {
            startActivity(Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS))
            result.success(null)
        } catch (error: Exception) {
            result.error("settings_unavailable", error.message, null)
        }
    }

    private fun openRoutineNotificationSettings(result: MethodChannel.Result) {
        val intent = Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
            putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
        }
        val resolved = intent.resolveActivity(packageManager)
        Log.i(
            TAG,
            "settings intent prepared: action=${Settings.ACTION_APP_NOTIFICATION_SETTINGS}, " +
                "package=$packageName, resolved=$resolved",
        )
        try {
            Log.i(TAG, "settings intent started")
            startActivity(intent)
            result.success(true)
        } catch (error: Exception) {
            Log.w(TAG, "direct app notification settings failed", error)
            try {
                val fallback = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                    data = Uri.parse("package:$packageName")
                }
                Log.i(TAG, "fallback settings intent started: $fallback")
                startActivity(fallback)
                result.success(true)
            } catch (fallbackError: Exception) {
                Log.e(TAG, "settings unavailable", fallbackError)
                result.error("settings_unavailable", fallbackError.message, null)
            }
        }
    }

    private fun setMusicMonitoring(enabled: Boolean, result: MethodChannel.Result) {
        musicPrefs().edit()
            .putBoolean("monitoring_enabled", enabled)
            .putBoolean("setup_pending", false)
            .apply()
        if (!enabled) {
            (getSystemService(NOTIFICATION_SERVICE) as NotificationManager)
                .cancel(MusicDetectionListener.NOTIFICATION_ID)
        }
        sendBroadcast(Intent(MusicDetectionListener.ACTION_REFRESH).setPackage(packageName))
        result.success(null)
    }

    private fun playOfflineSurah(argument: Any?, result: MethodChannel.Result) {
        val number = (argument as? Number)?.toInt()
        if (number == null || number !in 1..114) {
            result.error("invalid_surah", "Surah number must be 1 to 114", null)
            return
        }
        musicPrefs().edit().putInt("selected_surah", number).apply()
        Thread {
            val audioFile = QuranAudioFiles.ensureAvailable(this, number)
            runOnUiThread {
                if (audioFile == null) {
                    result.success(false)
                } else {
                    val intent = Intent(this, QuranPlaybackService::class.java).apply {
                        action = QuranPlaybackService.ACTION_PLAY
                        putExtra(QuranPlaybackService.EXTRA_SURAH, number)
                    }
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) startForegroundService(intent)
                    else startService(intent)
                    result.success(true)
                }
            }
        }.start()
    }

    private fun saveMusicAction(source: Intent?) {
        val action = when (source?.action) {
            ACTION_PLAY_QURAN -> "play_quran"
            ACTION_CHOOSE_SURAH -> "choose_surah"
            else -> null
        } ?: return
        getSharedPreferences(ACTION_PREFS, MODE_PRIVATE).edit()
            .putString(KEY_PENDING_ACTION, action)
            .apply()
        musicChannel?.invokeMethod("onMusicAction", action)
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
        if (requestCode == MUSIC_NOTIFICATION_PERMISSION_REQUEST) {
            pendingMusicPermissionResult?.success(
                grantResults.size == 1 && grantResults[0] == PackageManager.PERMISSION_GRANTED,
            )
            pendingMusicPermissionResult = null
            return
        }
        if (requestCode != CALL_PERMISSION_REQUEST) return
        pendingPermissionResult?.success(
            grantResults.size == 2 && grantResults.all { it == PackageManager.PERMISSION_GRANTED },
        )
        pendingPermissionResult = null
    }

    companion object {
        private const val TAG = "RoutineNotifications"
        private const val ROUTINE_NOTIFICATION_CHANNEL =
            "com.example.mujahid/routine_notifications"
        private const val CONTACT_PICK_REQUEST = 8801
        private const val CALL_PERMISSION_REQUEST = 8802
        private const val MUSIC_NOTIFICATION_PERMISSION_REQUEST = 8803
        private const val MUSIC_PREFS = "MusicDetectionPrefs"
        private const val ACTION_PREFS = "MusicNotificationActions"
        private const val KEY_PENDING_ACTION = "pending_action"
        const val ACTION_PLAY_QURAN = "com.example.mujahid.PLAY_QURAN"
        const val ACTION_CHOOSE_SURAH = "com.example.mujahid.CHOOSE_SURAH"
    }
}
