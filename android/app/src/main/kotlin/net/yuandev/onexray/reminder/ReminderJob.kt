package net.yuandev.onexray.reminder

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.util.Log
import androidx.core.app.NotificationCompat
import net.yuandev.onexray.MainActivity
import net.yuandev.onexray.R
import java.io.File
import java.time.LocalDate
import java.util.concurrent.TimeUnit
import kotlin.concurrent.thread

/** Reminds about plans that end while the app stays closed. No network. */
class ReminderJob : JobService() {
    override fun onStartJob(params: JobParameters): Boolean {
        thread(name = "romath-reminders") {
            try {
                check(applicationContext)
            } catch (error: Exception) {
                Log.w("RomathReminder", "Reminder check failed", error)
            }
            jobFinished(params, false)
        }
        return true
    }

    override fun onStopJob(params: JobParameters) = true

    companion object {
        private const val JOB_ID = 7302
        private const val PREFERENCES = "romath_reminders"
        private const val KEY_SENT = "sent"
        private const val CHANNEL_ID = "romath.reminders"
        private const val QUIET_CHANNEL_ID = "romath.month"

        fun schedule(context: Context) {
            val scheduler = context.getSystemService(JobScheduler::class.java) ?: return
            if (scheduler.getPendingJob(JOB_ID) != null) return
            scheduler.schedule(
                JobInfo.Builder(JOB_ID, ComponentName(context, ReminderJob::class.java))
                    .setPeriodic(TimeUnit.HOURS.toMillis(12))
                    .setPersisted(true)
                    .build(),
            )
        }

        fun read(context: Context): Reminders = Reminders.parse(text(context, "reminders.json"))

        private fun text(context: Context, name: String): String? =
            File(context.filesDir, name).takeIf { it.isFile }?.readText()

        private fun check(context: Context) {
            val preferences = context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
            val sent = preferences.getStringSet(KEY_SENT, emptySet()).orEmpty().toSet()
            val usage = text(context, "usage.json").orEmpty()
            val (due, kept) = read(context).due(
                System.currentTimeMillis() / 1000,
                LocalDate.now(),
                sent,
            ) { month -> "\"${month.toString().take(7)}-" in usage }
            val shown = due.filter { notify(context, it) }.map { it.key }
            preferences.edit().putStringSet(KEY_SENT, kept + shown).apply()
        }

        /** False without permission, so that a later check can still remind. */
        private fun notify(context: Context, due: Reminders.Due): Boolean {
            val manager = context.getSystemService(NotificationManager::class.java) ?: return false
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
                PackageManager.PERMISSION_GRANTED
            ) {
                return false
            }
            if (!manager.areNotificationsEnabled()) return false
            val quiet = due.kind == Reminders.Kind.MONTH
            val channel = if (quiet) QUIET_CHANNEL_ID else CHANNEL_ID
            manager.createNotificationChannel(
                NotificationChannel(
                    channel,
                    context.getString(
                        if (quiet) R.string.reminder_month_channel else R.string.reminder_channel,
                    ),
                    if (quiet) NotificationManager.IMPORTANCE_LOW
                    else NotificationManager.IMPORTANCE_DEFAULT,
                ),
            )
            val title = when (due.kind) {
                Reminders.Kind.EXPIRY -> if (due.days == 1) {
                    context.getString(R.string.reminder_expiry_last)
                } else {
                    context.resources.getQuantityString(
                        R.plurals.reminder_expiry, due.days, due.days,
                    )
                }
                Reminders.Kind.TRAFFIC -> context.getString(R.string.reminder_traffic)
                Reminders.Kind.MONTH -> context.getString(R.string.reminder_month)
            }
            val text = when (due.kind) {
                Reminders.Kind.MONTH -> context.getString(R.string.reminder_month_text)
                else -> context.getString(R.string.reminder_renew, due.plan)
            }
            val id = JOB_ID + 1 + (due.key.hashCode() and 0xffff)
            val open = PendingIntent.getActivity(
                context,
                id,
                Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
            manager.notify(
                id,
                NotificationCompat.Builder(context, channel)
                    .setSmallIcon(R.drawable.ic_update_notification)
                    .setContentTitle(title)
                    .setContentText(text)
                    .setStyle(NotificationCompat.BigTextStyle().bigText(text))
                    .setContentIntent(open)
                    .setAutoCancel(true)
                    .build(),
            )
            return true
        }
    }
}
