package com.example.task_tracker

import android.app.*
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import org.json.JSONArray
import org.json.JSONObject

class ReminderReceiver : BroadcastReceiver() {
    companion object {
        private const val channel = "questify_tasks"
        private const val prefs = "questify_reminders"

        private fun alarm(context: Context, event: JSONObject): PendingIntent {
            val intent = Intent(context, ReminderReceiver::class.java)
                .setData(Uri.parse("questify://task/" + event.getString("id")))
                .putExtra("title", event.getString("title"))
            return PendingIntent.getBroadcast(context, 0, intent, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        }

        fun replace(context: Context, json: String) {
            val storage = context.getSharedPreferences(prefs, Context.MODE_PRIVATE)
            val manager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val old = JSONArray(storage.getString("events", "[]"))
            for (i in 0 until old.length()) manager.cancel(alarm(context, old.getJSONObject(i)))
            val events = JSONArray(json)
            for (i in 0 until events.length()) {
                val item = events.getJSONObject(i)
                val at = item.getLong("at")
                if (at > System.currentTimeMillis()) {
                    manager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, alarm(context, item))
                }
            }
            storage.edit().putString("events", json).apply()
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == Intent.ACTION_BOOT_COMPLETED) {
            replace(context, context.getSharedPreferences(prefs, Context.MODE_PRIVATE).getString("events", "[]") ?: "[]")
            return
        }
        val title = intent.getStringExtra("title") ?: return
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            manager.createNotificationChannel(NotificationChannel(channel, "Задачи Questify", NotificationManager.IMPORTANCE_DEFAULT))
            Notification.Builder(context, channel)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }
        val open = PendingIntent.getActivity(context, 0, Intent(context, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE)
        manager.notify(intent.dataString, 1, builder.setSmallIcon(android.R.drawable.ic_popup_reminder)
            .setContentTitle("Questify").setContentText(title).setAutoCancel(true).setContentIntent(open).build())
    }
}

