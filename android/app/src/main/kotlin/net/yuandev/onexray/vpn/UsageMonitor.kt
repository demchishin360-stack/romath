package net.yuandev.onexray.vpn

import android.content.Context
import android.os.SystemClock
import android.util.AtomicFile
import com.elvishew.xlog.XLog
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import java.io.File
import java.time.LocalDate

/** Files the time and traffic of a session once a minute, app open or not. */
class UsageMonitor(
    private val context: Context,
    private val scope: CoroutineScope,
    private val read: (Int) -> TrafficSample,
) {
    private var job: Job? = null
    private var server = ""
    private var last = 0L
    private var upload = 0L
    private var download = 0L

    @Synchronized
    fun start(metricsPort: String?, metadataJson: String?) {
        stop(null)
        server = UsageBook.serverName(metadataJson)
        last = SystemClock.elapsedRealtime()
        upload = 0
        download = 0
        val port = metricsPort?.toIntOrNull()?.takeIf { it in 1..65535 }
        job = scope.launch {
            while (isActive) {
                delay(60_000)
                val sample = port?.let { runCatching { read(it) }.getOrNull() }
                synchronized(this@UsageMonitor) { if (isActive) store(sample) }
            }
        }
    }

    /** [latest] is the last shown sample; the core may already be stopping. */
    @Synchronized
    fun stop(latest: TrafficSample?) {
        val running = job ?: return
        running.cancel()
        job = null
        store(latest)
    }

    private fun store(sample: TrafficSample?) {
        val now = SystemClock.elapsedRealtime()
        val seconds = (now - last) / 1000
        val up = sample?.let { it.uplink - upload } ?: 0
        val down = sample?.let { it.downlink - download } ?: 0
        last += seconds * 1000
        if (sample != null) {
            upload = maxOf(upload, sample.uplink)
            download = maxOf(download, sample.downlink)
        }
        try {
            val file = AtomicFile(File(context.filesDir, "usage.json"))
            val book = UsageBook.decode(
                runCatching { file.readFully().toString(Charsets.UTF_8) }.getOrNull(),
            )
            book.add(LocalDate.now(), server, seconds, up, down)
            val output = file.startWrite()
            try {
                output.write(book.encode().toByteArray(Charsets.UTF_8))
                file.finishWrite(output)
            } catch (error: Exception) {
                file.failWrite(output)
                throw error
            }
        } catch (error: Exception) {
            // Counting never affects the VPN itself.
            XLog.w("Save usage failed", error)
        }
    }
}
