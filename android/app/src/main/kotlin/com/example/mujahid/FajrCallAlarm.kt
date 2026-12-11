package com.example.mujahid

import android.Manifest
import android.app.AlarmManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.telecom.TelecomManager
import android.util.Log
import androidx.core.content.ContextCompat
import org.json.JSONArray
import org.json.JSONObject

private const val ALARM_PREFS = "fajr_local_call_alarms"
private const val ALARM_RECORDS = "records"

object FajrCallAlarmStore {
    fun scheduleList(context: Context, args: Map<*, *>) {
        val listId = args["listId"] as? String ?: error("Missing schedule id")
        val listName = args["listName"] as? String ?: "صحبة الفجر"
        val callsJson = args["callsJson"] as? String ?: "[]"
        val intervalMinutes = (args["intervalMinutes"] as? Number)?.toInt()?.coerceIn(1, 30) ?: 5
        val schedules = args["schedules"] as? List<*> ?: emptyList<Any>()
        val repeatDays = args["repeatDays"] as? List<*> ?: emptyList<Any>()
        val allPrayers = args["allPrayers"] as? Boolean ?: false
        val calls = JSONArray(callsJson)
        require(calls.length() > 0) { "أضف رقمًا واحدًا على الأقل." }
        require(schedules.isNotEmpty()) { "لا توجد مواعيد صلاة قادمة." }
        cancelList(context, listId)
        val duration = maxOf(45 * 60_000L, calls.length() * intervalMinutes * 60_000L + 60 * 60_000L)
        for (rawSchedule in schedules) {
            val schedule = rawSchedule as? Map<*, *> ?: continue
            val triggers = schedule["triggers"] as? List<*> ?: emptyList<Any>()
            val orderedTriggers = triggers.filterIsInstance<Number>()
                .map { it.toLong() }
                .filter { it > System.currentTimeMillis() }
                .sorted()
            val at = orderedTriggers.firstOrNull() ?: continue
            val future = JSONArray().apply {
                orderedTriggers.drop(1).forEach { put(it) }
            }
            scheduleRecord(context, JSONObject().apply {
                put("listId", listId)
                put("listName", listName)
                put("prayerName", schedule["prayerName"] as? String ?: "الفجر")
                put("triggerAt", at)
                put("futureTriggers", future)
                put("allPrayers", allPrayers)
                put("callsJson", callsJson)
                put("index", 0)
                put("intervalMinutes", intervalMinutes)
                put("duration", duration)
                put("deadline", at + duration)
                put("repeatDays", if (allPrayers) JSONArray() else JSONArray(repeatDays))
                put("hour", (schedule["hour"] as? Number)?.toInt() ?: 5)
                put("minute", (schedule["minute"] as? Number)?.toInt() ?: 0)
                put("isStart", true)
                put("waitingForCallEnd", false)
            })
        }
    }

    fun cancelList(context: Context, listId: String) {
        val records = records(context)
        val kept = JSONArray()
        for (index in 0 until records.length()) {
            val record = records.getJSONObject(index)
            if (record.optString("listId") == listId) {
                alarmManager(context).cancel(pendingIntent(context, record))
            } else {
                kept.put(record)
            }
        }
        saveRecords(context, kept)
    }

    internal fun scheduleNext(context: Context, current: JSONObject, at: Long, index: Int, waiting: Boolean) {
        val next = JSONObject(current.toString()).apply {
            put("triggerAt", at)
            put("index", index)
            put("waitingForCallEnd", waiting)
            put("isStart", false)
        }
        scheduleRecord(context, next)
    }

    internal fun scheduleNextOccurrence(context: Context, current: JSONObject, after: Long) {
        if (current.optBoolean("allPrayers")) {
            val future = current.optJSONArray("futureTriggers") ?: return
            val afterTime = maxOf(after, System.currentTimeMillis())
            val nextIndex = (0 until future.length()).firstOrNull {
                future.optLong(it) > afterTime
            } ?: return
            val remaining = JSONArray()
            for (index in nextIndex + 1 until future.length()) {
                remaining.put(future.getLong(index))
            }
            val next = JSONObject(current.toString()).apply {
                val nextAt = future.getLong(nextIndex)
                put("triggerAt", nextAt)
                put("futureTriggers", remaining)
                put("index", 0)
                put("deadline", nextAt + optLong("duration", 3 * 60 * 60_000L))
                put("isStart", true)
                put("waitingForCallEnd", false)
            }
            scheduleRecord(context, next)
            return
        }
        val days = current.optJSONArray("repeatDays") ?: return
        if (days.length() == 0) return
        val calendar = java.util.Calendar.getInstance().apply {
            timeInMillis = maxOf(after, current.optLong("triggerAt"))
            set(java.util.Calendar.SECOND, 0)
            set(java.util.Calendar.MILLISECOND, 0)
        }
        val selected = (0 until days.length()).map { days.optInt(it) }.toSet()
        var nextAt: Long? = null
        for (offset in 1..8) {
            val candidate = (calendar.clone() as java.util.Calendar).apply {
                add(java.util.Calendar.DAY_OF_YEAR, offset)
                set(java.util.Calendar.HOUR_OF_DAY, current.optInt("hour", 5))
                set(java.util.Calendar.MINUTE, current.optInt("minute", 0))
            }
            val dartWeekday = if (candidate.get(java.util.Calendar.DAY_OF_WEEK) == java.util.Calendar.SUNDAY) 7 else candidate.get(java.util.Calendar.DAY_OF_WEEK) - 1
            if (dartWeekday in selected) {
                nextAt = candidate.timeInMillis
                break
            }
        }
        val at = nextAt ?: return
        val next = JSONObject(current.toString()).apply {
            put("triggerAt", at)
            put("index", 0)
            put("deadline", at + current.optLong("duration", 3 * 60 * 60_000L))
            put("isStart", true)
            put("waitingForCallEnd", false)
        }
        scheduleRecord(context, next)
    }

    internal fun remove(context: Context, current: JSONObject) {
        val id = requestId(current)
        val records = records(context)
        val kept = JSONArray()
        for (index in 0 until records.length()) {
            val record = records.getJSONObject(index)
            if (requestId(record) != id) kept.put(record)
        }
        saveRecords(context, kept)
    }

    internal fun restore(context: Context) {
        val now = System.currentTimeMillis()
        val records = records(context)
        val kept = JSONArray()
        for (index in 0 until records.length()) {
            val record = records.getJSONObject(index)
            if (record.optLong("triggerAt") > now) {
                kept.put(record)
                try { setAlarm(context, record) } catch (error: Exception) {
                    Log.w("FajrCall", "Could not restore a scheduled call", error)
                }
            }
        }
        saveRecords(context, kept)
    }

    internal fun appendHistory(context: Context, listName: String, name: String, phone: String, status: String) {
        val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val historyKey = "flutter.fajr_local_history"
        val history = try { JSONArray(prefs.getString(historyKey, "[]")) } catch (_: Exception) { JSONArray() }
        val updated = JSONArray().put(JSONObject().apply {
            put("listName", listName)
            put("contactName", name)
            put("phone", phone)
            put("startedAt", java.time.Instant.now().toString())
            put("status", status)
        })
        for (index in 0 until minOf(history.length(), 499)) updated.put(history.get(index))
        prefs.edit().putString(historyKey, updated.toString()).apply()
    }

    private fun scheduleRecord(context: Context, record: JSONObject) {
        val records = records(context)
        records.put(record)
        saveRecords(context, records)
        setAlarm(context, record)
    }

    private fun setAlarm(context: Context, record: JSONObject) {
        val alarm = alarmManager(context)
        val pi = pendingIntent(context, record)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && !alarm.canScheduleExactAlarms()) {
            throw SecurityException("اسمح للتطبيق بالتنبيهات الدقيقة من إعدادات أندرويد.")
        }
        val triggerAt = record.getLong("triggerAt")
        if (record.optBoolean("isStart")) {
            val showIntent = PendingIntent.getActivity(
                context,
                requestId(record) xor 0x40000000,
                Intent(context, MainActivity::class.java),
                PendingIntent.FLAG_UPDATE_CURRENT or if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0,
            )
            alarm.setAlarmClock(AlarmManager.AlarmClockInfo(triggerAt, showIntent), pi)
        } else {
            alarm.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAt, pi)
        }
    }

    private fun pendingIntent(context: Context, record: JSONObject): PendingIntent {
        val listId = record.optString("listId")
        val at = record.optLong("triggerAt")
        val index = record.optInt("index")
        val waiting = record.optBoolean("waitingForCallEnd")
        val intent = Intent(context, FajrCallAlarmReceiver::class.java).apply {
            action = "com.example.mujahid.FAJR_CALL"
            data = Uri.parse("fajr-call://$listId/$at/$index/$waiting")
            putExtra("record", record.toString())
        }
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
        return PendingIntent.getBroadcast(context, requestId(record), intent, flags)
    }

    private fun requestId(record: JSONObject): Int =
        "${record.optString("listId")}:${record.optLong("triggerAt")}:${record.optInt("index")}:${record.optBoolean("waitingForCallEnd")}".hashCode() and 0x7fffffff

    private fun records(context: Context): JSONArray {
        val prefs = context.getSharedPreferences(ALARM_PREFS, Context.MODE_PRIVATE)
        return try { JSONArray(prefs.getString(ALARM_RECORDS, "[]")) } catch (_: Exception) { JSONArray() }
    }

    private fun saveRecords(context: Context, records: JSONArray) {
        context.getSharedPreferences(ALARM_PREFS, Context.MODE_PRIVATE).edit()
            .putString(ALARM_RECORDS, records.toString()).commit()
    }

    private fun alarmManager(context: Context) = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
}

class FajrCallAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val raw = intent.getStringExtra("record") ?: return
        val record = try { JSONObject(raw) } catch (_: Exception) { return }
        FajrCallAlarmStore.remove(context, record)
        val calls = try { JSONArray(record.getString("callsJson")) } catch (_: Exception) { return }
        val index = record.optInt("index")
        if (index !in 0 until calls.length() || System.currentTimeMillis() > record.optLong("deadline")) return

        if (record.optBoolean("isStart")) {
            FajrCallAlarmStore.scheduleNextOccurrence(context, record, System.currentTimeMillis())
        }

        val telecom = context.getSystemService(Context.TELECOM_SERVICE) as? TelecomManager ?: return
        val hasCallPermission = ContextCompat.checkSelfPermission(context, Manifest.permission.CALL_PHONE) == PackageManager.PERMISSION_GRANTED
        val hasPhoneStatePermission = ContextCompat.checkSelfPermission(context, Manifest.permission.READ_PHONE_STATE) == PackageManager.PERMISSION_GRANTED
        if (!hasPhoneStatePermission) {
            val contact = calls.optJSONObject(index)
            FajrCallAlarmStore.appendHistory(
                context,
                record.optString("listName"),
                contact?.optString("name").orEmpty(),
                contact?.optString("phone").orEmpty(),
                "permission_missing",
            )
            return
        }
        val waitingForEnd = record.optBoolean("waitingForCallEnd")
        val now = System.currentTimeMillis()

        if (waitingForEnd) {
            val stillInCall = try { hasPhoneStatePermission && telecom.isInCall } catch (_: Exception) { false }
            if (stillInCall) {
                FajrCallAlarmStore.scheduleNext(context, record, now + CALL_STATE_RECHECK_MS, index, true)
                return
            }
            FajrCallAlarmStore.scheduleNext(
                context,
                record,
                now + record.optInt("intervalMinutes", 5) * 60_000L,
                index + 1,
                false,
            )
            return
        }

        val alreadyInCall = try { hasPhoneStatePermission && telecom.isInCall } catch (_: Exception) { false }
        if (alreadyInCall) {
            FajrCallAlarmStore.scheduleNext(context, record, now + CALL_STATE_RECHECK_MS, index, false)
            return
        }

        val contact = calls.optJSONObject(index) ?: return
        val name = contact.optString("name")
        val phone = contact.optString("phone")
        if (!hasCallPermission || phone.isBlank()) {
            FajrCallAlarmStore.appendHistory(context, record.optString("listName"), name, phone, "permission_missing")
            return
        }
        try {
            telecom.placeCall(Uri.fromParts("tel", phone, null), Bundle())
            FajrCallAlarmStore.appendHistory(context, record.optString("listName"), name, phone, "started")
            FajrCallAlarmStore.scheduleNext(context, record, now + 20_000L, index, true)
        } catch (error: Exception) {
            Log.e("FajrCall", "Could not start scheduled call", error)
            FajrCallAlarmStore.appendHistory(context, record.optString("listName"), name, phone, "failed")
        }
    }
}

private const val CALL_STATE_RECHECK_MS = 30_000L

class FajrCallBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == Intent.ACTION_BOOT_COMPLETED || intent.action == Intent.ACTION_MY_PACKAGE_REPLACED) {
            FajrCallAlarmStore.restore(context)
        }
    }
}
