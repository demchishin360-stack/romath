package net.yuandev.onexray.widget

import android.app.ActivityOptions
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.os.Build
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

    companion object {
        private const val ACTION_START = "net.yuandev.onexray.widget.START_VPN"
        private const val ACTION_REFRESH = "net.yuandev.onexray.widget.REFRESH"

        // The providers and VPN service share :native. No counters are written to
        // SharedPreferences, and the stopped Flutter process is not a producer.
        private var status = VpnStatus.DISCONNECTED
        private var sample: TrafficSample? = null
        private var connectedAt = 0L
        private var shownBig = R.layout.widget_big_dot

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
                if (big.isNotEmpty()) manager.partiallyUpdateAppWidget(
                    big,
                    RemoteViews(context.packageName, shownBig)
                        .apply { setRates(context) },
                )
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

        private fun render(context: Context, manager: AppWidgetManager, ids: IntArray) {
            if (ids.isEmpty()) return
            val look = WidgetLook.read(context)
            shownBig = if (look?.material == true) R.layout.widget_big_plain else R.layout.widget_big_dot
            val views = RemoteViews(context.packageName, shownBig).apply {
                setTextViewText(R.id.traffic_download_label, "↓ " + context.getString(R.string.traffic_download))
                setTextViewText(R.id.traffic_upload_label, "↑ " + context.getString(R.string.traffic_upload))
                setTextViewText(R.id.traffic_status, context.getString(statusLabel()))
                setInt(R.id.traffic_status_dot, "setImageLevel", when {
                    status == VpnStatus.CONNECTED -> 2
                    busy -> 1
                    else -> 0
                })
                look?.let {
                    for (id in listOf(R.id.traffic_title, R.id.traffic_status,
                        R.id.traffic_download_speed, R.id.traffic_upload_speed))
                        it.color(context, this, id, "setTextColor", "ink")
                    for (id in listOf(R.id.traffic_download_label, R.id.traffic_upload_label))
                        it.color(context, this, id, "setTextColor", "dim")
                    it.color(context, this, R.id.traffic_status_dot, "setColorFilter",
                        if (status == VpnStatus.CONNECTED || busy) "on" else "off")
                }
                setRates(context)
                setCommon(context, look)
            }
            manager.updateAppWidget(ids, views)
        }

        fun renderSmall(context: Context, manager: AppWidgetManager, ids: IntArray) {
            if (ids.isEmpty()) return
            val look = WidgetLook.read(context)
            val layout = if (look?.material == true) R.layout.widget_small_plain else R.layout.widget_small_dot
            val connected = status == VpnStatus.CONNECTED
            val views = RemoteViews(context.packageName, layout).apply {
                setViewVisibility(R.id.widget_time, if (connected) View.VISIBLE else View.GONE)
                setViewVisibility(R.id.widget_caption, if (connected) View.GONE else View.VISIBLE)
                // The launcher counts the seconds itself.
                setChronometer(R.id.widget_time, connectedAt, null, connected)
                setTextViewText(R.id.widget_caption, context.getString(
                    if (busy) R.string.widget_small_wait else R.string.widget_small_off))
                look?.let {
                    it.color(context, this, R.id.widget_time, "setTextColor", "ink")
                    it.color(context, this, R.id.widget_caption, "setTextColor", "ink")
                }
                setCommon(context, look)
            }
            manager.updateAppWidget(ids, views)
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

        private fun RemoteViews.setRates(context: Context) {
            setRate(R.id.traffic_download_speed, sample?.downloadSpeed, context.getString(R.string.traffic_download))
            setRate(R.id.traffic_upload_speed, sample?.uploadSpeed, context.getString(R.string.traffic_upload))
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

        private fun RemoteViews.setRate(viewId: Int, bytes: Long?, direction: String) {
            val text = bytes?.let { "${TrafficSample.formatBytes(it)}/s" } ?: "—"
            setTextViewText(viewId, text)
            setContentDescription(viewId, "$direction $text")
        }
    }
}
