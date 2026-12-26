package net.yuandev.onexray.widget

import android.app.ActivityOptions
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.os.Build
import android.os.Bundle
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider
import net.yuandev.onexray.AppActivity
import net.yuandev.onexray.R
import net.yuandev.onexray.pigeon.VpnStatus
import net.yuandev.onexray.vpn.OneVpnService
import net.yuandev.onexray.vpn.TrafficSample
import net.yuandev.onexray.vpn.VpnController
import java.util.Locale

class TrafficWidgetProvider : HomeWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == Intent.ACTION_LOCALE_CHANGED || intent.action == ACTION_REFRESH) {
            redraw(context)
            return
        }
        if (intent.action != ACTION_START) {
            super.onReceive(context, intent)
            return
        }
        // Neither a TUN address nor the widget's last rendering identifies a
        // running OneXray instance. The service handles repeated starts itself.
        when (VpnController.startSavedVpn(context)) {
            VpnController.SavedStartResult.STARTED -> publish(context, VpnStatus.CONNECTING)
            VpnController.SavedStartResult.OPEN_APP -> {
                try {
                    openAppForStart(context)
                } catch (error: Exception) {
                    VpnController.reportStartFailure(context, error.message)
                }
            }
            VpnController.SavedStartResult.FAILED -> {
                publish(context, VpnStatus.DISCONNECTED)
                VpnController.reportStartFailure(context, VpnController.lastError)
            }
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) = render(context, appWidgetManager, appWidgetIds)

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) = render(context, appWidgetManager, intArrayOf(appWidgetId))

    companion object {
        private const val ACTION_START = "net.yuandev.onexray.widget.START_VPN"
        private const val ACTION_REFRESH = "net.yuandev.onexray.widget.REFRESH"

        // The providers and VPN service share :native. No counters are written to
        // SharedPreferences, and the stopped Flutter process is not a producer.
        private var status = VpnStatus.DISCONNECTED
        private var sample: TrafficSample? = null
        private var connectedAt = 0L
        /** The last drawn look uses the dot face. */
        private var dots = true
        private var ringDots = SecondRing.circle

        /** The app process asks :native to draw the new look. */
        fun requestRefresh(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            if (ids(context, manager, TrafficWidgetProvider::class.java).isEmpty() &&
                ids(context, manager, SmallWidgetProvider::class.java).isEmpty()) return
            context.sendBroadcast(
                Intent(context, TrafficWidgetProvider::class.java).setAction(ACTION_REFRESH),
            )
        }

        fun publish(context: Context, status: VpnStatus, sample: TrafficSample? = null) {
            val sameState = status == this.status && sample != null && this.sample != null
            if (status == VpnStatus.CONNECTED && this.status != status) {
                connectedAt = SystemClock.elapsedRealtime()
            }
            this.status = status
            this.sample = sample
            val manager = AppWidgetManager.getInstance(context)
            val big = ids(context, manager, TrafficWidgetProvider::class.java)
            if (sameState) {
                // Every second: only the numbers, without sending the pictures.
                for (id in big) manager.partiallyUpdateAppWidget(id,
                    RemoteViews(context.packageName, bigLayout()).apply {
                        setRates(context, manager, id)
                        if (dots) setSeconds()
                    })
                val small = ids(context, manager, SmallWidgetProvider::class.java)
                if (dots && small.isNotEmpty()) manager.partiallyUpdateAppWidget(small,
                    RemoteViews(context.packageName, R.layout.widget_small_dot).apply {
                        setClock(context)
                        setSeconds()
                    })
                return
            }
            render(context, manager, big)
            renderSmall(context, manager, ids(context, manager, SmallWidgetProvider::class.java))
        }

        private fun redraw(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            render(context, manager, ids(context, manager, TrafficWidgetProvider::class.java))
            renderSmall(context, manager, ids(context, manager, SmallWidgetProvider::class.java))
        }

        private fun ids(context: Context, manager: AppWidgetManager, provider: Class<*>): IntArray =
            manager.getAppWidgetIds(ComponentName(context, provider))

        private fun bigLayout() = if (dots) R.layout.widget_big_dot else R.layout.widget_big_plain

        private fun render(context: Context, manager: AppWidgetManager, ids: IntArray) {
            if (ids.isEmpty()) return
            val look = WidgetLook.read(context)
            dots = look?.material != true
            val lit = status == VpnStatus.CONNECTED || busy
            for (id in ids) {
                val scale = scale(manager, id)
                manager.updateAppWidget(id, RemoteViews(context.packageName, bigLayout()).apply {
                    setLabel(context, R.id.traffic_title, context.getString(R.string.quick_settings_tile_label), 20 * scale)
                    setLabel(context, R.id.traffic_status, context.getString(statusLabel()), 14 * scale)
                    setLabel(context, R.id.traffic_download_label,
                        "↓ " + context.getString(R.string.traffic_download), 12 * scale)
                    setLabel(context, R.id.traffic_upload_label,
                        "↑ " + context.getString(R.string.traffic_upload), 12 * scale)
                    setInt(R.id.traffic_status_dot, "setImageLevel", when {
                        status == VpnStatus.CONNECTED -> 2
                        busy -> 1
                        else -> 0
                    })
                    look?.let {
                        for (text in listOf(R.id.traffic_title, R.id.traffic_status,
                            R.id.traffic_download_speed, R.id.traffic_upload_speed))
                            it.color(context, this, text, textColor(), "ink")
                        for (text in listOf(R.id.traffic_download_label, R.id.traffic_upload_label))
                            it.color(context, this, text, textColor(), "dim")
                        it.color(context, this, R.id.traffic_status_dot, "setColorFilter", if (lit) "on" else "off")
                    }
                    setRates(context, manager, id)
                    setCommon(context, look)
                })
            }
        }

        fun renderSmall(context: Context, manager: AppWidgetManager, ids: IntArray) {
            if (ids.isEmpty()) return
            val look = WidgetLook.read(context)
            dots = look?.material != true
            val layout = if (dots) R.layout.widget_small_dot else R.layout.widget_small_plain
            val connected = status == VpnStatus.CONNECTED
            val views = RemoteViews(context.packageName, layout).apply {
                setViewVisibility(R.id.widget_time, if (connected) View.VISIBLE else View.GONE)
                setViewVisibility(R.id.widget_caption, if (connected) View.GONE else View.VISIBLE)
                // The launcher counts the seconds itself.
                setChronometer(R.id.widget_time, connectedAt, null, connected)
                setLabel(context, R.id.widget_caption, context.getString(
                    if (busy) R.string.widget_small_wait else R.string.widget_small_off), 16f)
                if (dots) {
                    setViewVisibility(R.id.widget_clock, View.GONE)
                    if (connected && sample != null) setClock(context)
                }
                look?.let {
                    it.color(context, this, R.id.widget_time, "setTextColor", "ink")
                    it.color(context, this, R.id.widget_caption, textColor(), "ink")
                    if (dots) it.color(context, this, R.id.widget_clock, textColor(), "ink")
                }
                setCommon(context, look)
            }
            manager.updateAppWidget(ids, views)
        }

        /** The ring counts the current minute in red. */
        private fun RemoteViews.setSeconds() {
            val red = if (status != VpnStatus.CONNECTED) 0
                else SecondRing.red((SystemClock.elapsedRealtime() - connectedAt) / 1000)
            if (red > 0) setImageViewBitmap(R.id.widget_seconds, SecondRing.draw(ringDots, red))
            setViewVisibility(R.id.widget_seconds, if (red > 0) View.VISIBLE else View.GONE)
        }

        /** The dot face cannot tick by itself; samples come every second. */
        private fun RemoteViews.setClock(context: Context) {
            val seconds = (SystemClock.elapsedRealtime() - connectedAt) / 1000
            val text = String.format(Locale.ROOT, "%02d:%02d:%02d", seconds / 3600, seconds / 60 % 60, seconds % 60)
            setLabel(context, R.id.widget_clock, text, 16f)
            setViewVisibility(R.id.widget_clock, View.VISIBLE)
            setViewVisibility(R.id.widget_time, View.GONE)
        }

        private fun textColor() = if (dots) "setColorFilter" else "setTextColor"

        private fun RemoteViews.setLabel(context: Context, view: Int, text: String, size: Float) {
            if (dots) {
                setImageViewBitmap(view, DotText.draw(context, text, size))
                setContentDescription(view, text)
            } else {
                setTextViewText(view, text)
            }
        }

        /** Roomy cells carry larger dots. In portrait a host is min wide and max high. */
        private fun scale(manager: AppWidgetManager, id: Int): Float {
            val options = manager.getAppWidgetOptions(id)
            val roomy = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT) >= 160 &&
                options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH) >= 320
            return if (roomy) 1.25f else 1f
        }

        private val busy get() = status == VpnStatus.CONNECTING || status == VpnStatus.DISCONNECTING

        private fun statusLabel() = when (status) {
            VpnStatus.CONNECTED -> R.string.quick_settings_tile_status_connected
            VpnStatus.CONNECTING -> R.string.quick_settings_tile_status_connecting
            VpnStatus.DISCONNECTING -> R.string.quick_settings_tile_status_disconnecting
            else -> R.string.traffic_widget_disconnected
        }

        /** The backdrop, the button and the taps of both sizes. */
        private fun RemoteViews.setCommon(context: Context, look: WidgetLook?) {
            val connected = status == VpnStatus.CONNECTED
            setInt(R.id.traffic_widget, "setLayoutDirection", context.resources.configuration.layoutDirection)
            setOnClickPendingIntent(R.id.traffic_widget,
                HomeWidgetLaunchIntent.getActivity(context, AppActivity::class.java))
            if (look == null) {
                setImageViewResource(R.id.widget_ring, when {
                    connected -> R.drawable.widget_ring_on
                    busy -> R.drawable.widget_ring_wait
                    else -> R.drawable.widget_ring_off
                })
            } else {
                look.picture(context, this, R.id.widget_back, "back")
                look.picture(context, this, R.id.widget_ring, when {
                    connected -> "on"
                    busy -> "wait"
                    else -> "off"
                })
            }
            if (dots) {
                ringDots = look?.dots ?: SecondRing.circle
                look?.color(context, this, R.id.widget_seconds, "setColorFilter", "alarm")
                setSeconds()
            }
            setContentDescription(R.id.traffic_action, context.getString(when {
                busy -> statusLabel()
                connected -> R.string.traffic_stop_vpn
                else -> R.string.traffic_start_vpn
            }))
            setBoolean(R.id.traffic_action, "setEnabled", !busy)
            setOnClickPendingIntent(R.id.traffic_action, when {
                busy -> null
                connected -> PendingIntent.getService(
                    context, 102,
                    Intent(context, OneVpnService::class.java).setAction(OneVpnService.ACTION_STOP),
                    PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
                )
                else -> startIntent(context)
            })
        }

        private fun startIntent(context: Context): PendingIntent {
            return PendingIntent.getBroadcast(
                context, 101, Intent(context, TrafficWidgetProvider::class.java).setAction(ACTION_START),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
        }

        private fun openAppForStart(context: Context) {
            val creationOptions = ActivityOptions.makeBasic()
            if (Build.VERSION.SDK_INT >= 35) {
                creationOptions.setPendingIntentCreatorBackgroundActivityStartMode(
                    ActivityOptions.MODE_BACKGROUND_ACTIVITY_START_ALLOWED
                )
            }
            val openApp = PendingIntent.getActivity(
                context, 101, VpnController.buildShortcutStartIntent(context),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
                creationOptions.toBundle(),
            )
            val sendOptions = ActivityOptions.makeBasic()
            if (Build.VERSION.SDK_INT >= 34) {
                sendOptions.setPendingIntentBackgroundActivityStartMode(
                    ActivityOptions.MODE_BACKGROUND_ACTIVITY_START_ALLOWED
                )
            }
            openApp.send(context, 0, null, null, null, null, sendOptions.toBundle())
        }

        private fun RemoteViews.setRates(context: Context, manager: AppWidgetManager, id: Int) {
            val size = 17 * scale(manager, id)
            setRate(context, R.id.traffic_download_speed, sample?.downloadSpeed, R.string.traffic_download, size)
            setRate(context, R.id.traffic_upload_speed, sample?.uploadSpeed, R.string.traffic_upload, size)
        }

        private fun RemoteViews.setRate(context: Context, view: Int, bytes: Long?, direction: Int, size: Float) {
            val text = bytes?.let { "${TrafficSample.formatBytes(it)}/s" } ?: "—"
            setLabel(context, view, text, size)
            setContentDescription(view, "${context.getString(direction)} $text")
        }
    }
}
