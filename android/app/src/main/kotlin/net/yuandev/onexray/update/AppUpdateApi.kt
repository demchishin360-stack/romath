package net.yuandev.onexray.update

import android.app.Activity
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageInstaller
import android.os.Build
import android.os.Handler
import android.os.Looper
import androidx.core.content.ContextCompat
import androidx.core.content.IntentCompat
import com.elvishew.xlog.XLog
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import kotlin.concurrent.thread

/** Opens the update page from a notification and installs verified packages. */
class AppUpdateApi(private val activity: Activity) : MethodChannel.MethodCallHandler {
    private val main = Handler(Looper.getMainLooper())
    private var channel: MethodChannel? = null
    private var openRequested = false
    private var pending: MethodChannel.Result? = null
    private var receiver: BroadcastReceiver? = null

    fun attach(messenger: BinaryMessenger) {
        channel = MethodChannel(messenger, "romath/app_update").also {
            it.setMethodCallHandler(this)
        }
    }

    fun onIntent(intent: Intent?, running: Boolean) {
        if (intent?.getBooleanExtra(UpdateCheckJob.EXTRA_OPEN_UPDATE, false) != true) return
        intent.removeExtra(UpdateCheckJob.EXTRA_OPEN_UPDATE)
        // Recents can redeliver the original intent long after the tap.
        if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return
        openRequested = true
        if (running) channel?.invokeMethod("openUpdate", null)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "takeOpenRequest" -> {
                result.success(openRequested)
                openRequested = false
            }
            "install" -> install(call.arguments as? String, result)
            else -> result.notImplemented()
        }
    }

    private fun install(path: String?, result: MethodChannel.Result) {
        val file = path?.let(::File)
        if (file == null || !file.isFile) {
            result.error("missing", "Update package is missing", null)
            return
        }
        if (pending != null) {
            result.error("busy", "An installation is already waiting", null)
            return
        }
        pending = result
        thread(name = "romath-update-install") {
            try {
                commit(file)
            } catch (error: Exception) {
                main.post { finish { it.error("install", error.message, null) } }
            }
        }
    }

    private fun commit(file: File) {
        val installer = activity.packageManager.packageInstaller
        val params = PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL)
        params.setAppPackageName(activity.packageName)
        params.setSize(file.length())
        val id = installer.createSession(params)
        try {
            installer.openSession(id).use { session ->
                session.openWrite("romath.apk", 0, file.length()).use { output ->
                    file.inputStream().use { it.copyTo(output, 64 * 1024) }
                    session.fsync(output)
                }
                val action = "${activity.packageName}.UPDATE_STATUS"
                listen(action)
                val mutable = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    PendingIntent.FLAG_MUTABLE
                } else {
                    0
                }
                // The installer adds its status to this intent, so it is mutable.
                val status = PendingIntent.getBroadcast(
                    activity,
                    id,
                    Intent(action).setPackage(activity.packageName),
                    PendingIntent.FLAG_UPDATE_CURRENT or mutable,
                )
                session.commit(status.intentSender)
            }
        } catch (error: Exception) {
            runCatching { installer.abandonSession(id) }
            throw error
        }
    }

    private fun listen(action: String) {
        stopListening()
        receiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context, intent: Intent) = onStatus(intent)
        }.also {
            ContextCompat.registerReceiver(
                activity,
                it,
                IntentFilter(action),
                ContextCompat.RECEIVER_NOT_EXPORTED,
            )
        }
    }

    private fun onStatus(intent: Intent) {
        val message = intent.getStringExtra(PackageInstaller.EXTRA_STATUS_MESSAGE)
        when (val status = intent.getIntExtra(
            PackageInstaller.EXTRA_STATUS,
            PackageInstaller.STATUS_FAILURE,
        )) {
            PackageInstaller.STATUS_PENDING_USER_ACTION -> {
                val confirm = IntentCompat.getParcelableExtra(
                    intent, Intent.EXTRA_INTENT, Intent::class.java,
                )
                if (confirm == null) {
                    finish { it.error("install", "Android did not offer the installation", null) }
                } else {
                    activity.startActivity(confirm)
                }
            }
            PackageInstaller.STATUS_SUCCESS -> finish { it.success(true) }
            PackageInstaller.STATUS_FAILURE_ABORTED -> finish { it.success(false) }
            else -> {
                XLog.w("Update installation failed: $status $message")
                finish { it.error("install", message ?: "Status $status", status) }
            }
        }
    }

    private fun finish(report: (MethodChannel.Result) -> Unit) {
        stopListening()
        pending?.let(report)
        pending = null
    }

    private fun stopListening() {
        receiver?.let { runCatching { activity.unregisterReceiver(it) } }
        receiver = null
    }

    fun dispose() {
        stopListening()
        pending = null
        channel?.setMethodCallHandler(null)
        channel = null
    }
}
