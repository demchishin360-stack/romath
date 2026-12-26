package net.yuandev.onexray.update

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
import net.yuandev.onexray.reminder.ReminderJob
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.TimeUnit
import kotlin.concurrent.thread

/** Looks for a new Romath release about once a day, even while the app is closed. */
class UpdateCheckJob : JobService() {
    @Volatile private var worker: Thread? = null

    override fun onStartJob(params: JobParameters): Boolean {
        worker = thread(name = "romath-update-check") {
            val retry = try {
                check(applicationContext)
                false
            } catch (error: Exception) {
                // XLog is initialized only together with the Flutter engine.
                Log.w("RomathUpdate", "Background update check failed", error)
                true
            }
            jobFinished(params, retry)
        }
        return true
    }

    override fun onStopJob(params: JobParameters): Boolean {
        worker?.interrupt()
        return true
    }

    companion object {
        const val EXTRA_OPEN_UPDATE = "romath.openUpdate"

        private const val JOB_ID = 7301
        private const val NOTIFICATION_ID = 7301
        private const val CHANNEL_ID = "romath.updates"
        private const val PREFERENCES = "romath_app_update"
        private const val KEY_NOTIFIED = "notifiedVersion"
        private const val MAX_RESPONSE_BYTES = 1_000_000
        private const val LATEST_RELEASE =
            "https://api.github.com/repos/demchishin360-stack/romath/releases/latest"

        fun schedule(context: Context) {
            val scheduler = context.getSystemService(JobScheduler::class.java) ?: return
            if (scheduler.getPendingJob(JOB_ID) != null) return
            scheduler.schedule(
                JobInfo.Builder(JOB_ID, ComponentName(context, UpdateCheckJob::class.java))
                    .setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY)
                    .setPeriodic(TimeUnit.DAYS.toMillis(1))
                    .setPersisted(true)
                    .build(),
            )
        }

        private fun check(context: Context) {
            if (!ReminderJob.read(context).updates) return
            val packageName = if (Build.SUPPORTED_ABIS.firstOrNull() == "x86_64") {
                "Romath-android-x64.apk"
            } else {
                "Romath-android-arm64.apk"
            }
            val release = download()?.let { ReleaseFeed.parse(it, packageName) } ?: return
            val installed = context.packageManager
                .getPackageInfo(context.packageName, 0).versionName ?: return
            if (!ReleaseFeed.isNewer(release.version, installed)) return
            val preferences = context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
            if (preferences.getString(KEY_NOTIFIED, null) == release.version) return
            if (notify(context, release)) {
                preferences.edit().putString(KEY_NOTIFIED, release.version).apply()
            }
        }

        private fun download(): String? {
            val connection = URL(LATEST_RELEASE).openConnection() as HttpURLConnection
            return try {
                connection.connectTimeout = 15_000
                connection.readTimeout = 15_000
                connection.setRequestProperty("Accept", "application/vnd.github+json")
                connection.setRequestProperty("User-Agent", "Romath")
                when (val status = connection.responseCode) {
                    HttpURLConnection.HTTP_OK -> connection.inputStream.use { input ->
                        val bytes = input.readNBytesCompat(MAX_RESPONSE_BYTES + 1)
                        check(bytes.size <= MAX_RESPONSE_BYTES) { "Release response is too large" }
                        bytes.toString(Charsets.UTF_8)
                    }
                    // No release has been published yet.
                    HttpURLConnection.HTTP_NOT_FOUND -> null
                    else -> error("GitHub answered $status")
                }
            } finally {
                connection.disconnect()
            }
        }

        private fun java.io.InputStream.readNBytesCompat(limit: Int): ByteArray {
            val output = java.io.ByteArrayOutputStream()
            val buffer = ByteArray(8192)
            while (output.size() < limit) {
                val count = read(buffer, 0, minOf(buffer.size, limit - output.size()))
                if (count < 0) break
                output.write(buffer, 0, count)
            }
            return output.toByteArray()
        }

        /** False without permission, so that a later check can still notify. */
        private fun notify(context: Context, release: Release): Boolean {
            val manager = context.getSystemService(NotificationManager::class.java) ?: return false
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
                PackageManager.PERMISSION_GRANTED
            ) {
                return false
            }
            if (!manager.areNotificationsEnabled()) return false
            manager.createNotificationChannel(
                NotificationChannel(
                    CHANNEL_ID,
                    context.getString(R.string.update_channel_name),
                    NotificationManager.IMPORTANCE_HIGH,
                ),
            )
            val open = PendingIntent.getActivity(
                context,
                NOTIFICATION_ID,
                Intent(context, MainActivity::class.java)
                    .setAction("romath.action.OPEN_UPDATE")
                    .putExtra(EXTRA_OPEN_UPDATE, true)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
            val text = release.highlights.take(3).joinToString(", ")
                .ifEmpty { context.getString(R.string.update_notification_text) }
            manager.notify(
                NOTIFICATION_ID,
                NotificationCompat.Builder(context, CHANNEL_ID)
                    .setSmallIcon(R.drawable.ic_update_notification)
                    .setContentTitle(
                        context.getString(R.string.update_notification_title, release.version),
                    )
                    .setContentText(text)
                    .setStyle(NotificationCompat.BigTextStyle().bigText(text))
                    .setPriority(NotificationCompat.PRIORITY_HIGH)
                    .setContentIntent(open)
                    .setAutoCancel(true)
                    .build(),
            )
            return true
        }
    }
}
