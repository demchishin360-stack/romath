package net.yuandev.onexray.widget

import android.app.Application
import android.appwidget.AppWidgetHostView
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.res.Configuration
import android.graphics.Rect
import android.os.Bundle
import android.util.Xml
import android.view.View
import android.view.ViewGroup
import android.widget.ImageView
import android.widget.RemoteViews
import net.yuandev.onexray.R
import net.yuandev.onexray.pigeon.VpnStatus
import net.yuandev.onexray.vpn.TrafficSample
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import org.robolectric.annotation.Implementation
import org.robolectric.annotation.Implements
import org.robolectric.shadows.ShadowAppWidgetManager
import org.xmlpull.v1.XmlPullParser
import kotlin.math.ceil

/** Robolectric ignores partial updates; a host applies them to the shown view. */
@Implements(AppWidgetManager::class)
class PartialUpdates : ShadowAppWidgetManager() {
    @Implementation
    fun partiallyUpdateAppWidget(ids: IntArray, views: RemoteViews) {
        for (id in ids) partiallyUpdateAppWidget(id, views)
    }

    @Implementation
    fun partiallyUpdateAppWidget(id: Int, views: RemoteViews) =
        views.reapply(RuntimeEnvironment.getApplication(), getViewFor(id))
}

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [29, 30, 34], application = Application::class, qualifiers = "notnight-mdpi")
@GraphicsMode(GraphicsMode.Mode.NATIVE)
class TrafficWidgetLayoutTest {
    @Test fun legacyLauncherCanPlaceAndResizeToFourByTwo() {
        val context = RuntimeEnvironment.getApplication()
        val padding = AppWidgetHostView.getDefaultPaddingForWidget(
            context, ComponentName(context, TrafficWidgetProvider::class.java), null,
        )
        context.resources.getXml(R.xml.traffic_widget_info).use { parser ->
            while (parser.next() != XmlPullParser.START_TAG) { }
            val attributes = context.obtainStyledAttributes(Xml.asAttributeSet(parser), intArrayOf(
                android.R.attr.minWidth, android.R.attr.minHeight,
                android.R.attr.minResizeWidth, android.R.attr.minResizeHeight,
                android.R.attr.targetCellWidth, android.R.attr.targetCellHeight,
            ))
            try {
                assertEquals(4, attributes.getInt(4, 0))
                assertEquals(2, attributes.getInt(5, 0))
                // Android 11 Launcher3 uses the smallest cell in either orientation
                // plus host padding. Pixel 4 cells are 73dp wide / 66dp high:
                // https://developer.android.com/develop/ui/views/appwidgets/layouts
                for (offset in listOf(0, 2)) {
                    val width = attributes.getDimensionPixelSize(offset, 0)
                    val height = attributes.getDimensionPixelSize(offset + 1, 0)
                    assertEquals("legacy columns ($width dp)", 4,
                        ceil((width + padding.left + padding.right) / 73.0).toInt())
                    assertEquals("legacy rows ($height dp)", 2,
                        ceil((height + padding.top + padding.bottom) / 66.0).toInt())
                }
            } finally {
                attributes.recycle()
            }
        }
    }

    @Test fun representativeLayoutsKeepDataAndActionsVisible() {
        val cases = listOf(
            LayoutCase("en-rUS", 260 to 116, VpnStatus.CONNECTED),
            LayoutCase("ru", 260 to 116, VpnStatus.CONNECTED, 1.3f),
            LayoutCase("fa", 260 to 116, VpnStatus.CONNECTED, 1.3f, 1_048_566L),
            LayoutCase("zh-rCN", 260 to 116, VpnStatus.DISCONNECTED, 1.3f),
            LayoutCase("b+zh+Hant", 260 to 116, VpnStatus.CONNECTING),
            LayoutCase("en-rUS", 260 to 116, VpnStatus.DISCONNECTING),
            LayoutCase("ru", 276 to 220, VpnStatus.CONNECTED, 1.3f),
            LayoutCase("fa", 280 to 180, VpnStatus.CONNECTED),
            LayoutCase("en-rUS", 400 to 220, VpnStatus.CONNECTED),
            LayoutCase("zh-rCN", 554 to 117, VpnStatus.CONNECTED, 1.3f),
        )
        val context = RuntimeEnvironment.getApplication()
        val manager = shadowOf(AppWidgetManager.getInstance(context))
        val id = manager.createWidget(TrafficWidgetProvider::class.java, R.layout.widget_big_dot)
        for (case in cases) {
            RuntimeEnvironment.setQualifiers("${case.locale}-notnight-mdpi")
            val configuration = Configuration(context.resources.configuration).apply {
                fontScale = case.fontScale
            }
            @Suppress("DEPRECATION")
            context.resources.updateConfiguration(configuration, context.resources.displayMetrics)
            val sample = if (case.status == VpnStatus.CONNECTED)
                TrafficSample(104_752_742_400L, 104_752_742_400L, case.speed, case.speed) else null
            // A new state redraws everything, as the locale broadcast does.
            TrafficWidgetProvider.publish(context, VpnStatus.DISCONNECTED)
            TrafficWidgetProvider.publish(context, case.status, sample)
            val view = manager.getViewFor(id)
            layOut(view, case.dimensions)
            assertContentFits(view, case.status, case.toString())
        }
    }

    private data class LayoutCase(
        val locale: String,
        val dimensions: Pair<Int, Int>,
        val status: VpnStatus,
        val fontScale: Float = 1f,
        val speed: Long = 1_048_471_142L,
    )

    @Test fun roomyWidgetShowsLargerText() {
        val context = RuntimeEnvironment.getApplication()
        val manager = AppWidgetManager.getInstance(context)
        val id = shadowOf(manager).createWidget(TrafficWidgetProvider::class.java, R.layout.widget_big_dot)
        val heights = listOf(300 to 116, 373 to 201).map { (width, height) ->
            manager.updateAppWidgetOptions(id, Bundle().apply {
                putInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, width)
                putInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, height)
            })
            TrafficWidgetProvider.publish(context, VpnStatus.DISCONNECTED)
            shadowOf(manager).getViewFor(id).findViewById<ImageView>(R.id.traffic_title).drawable.intrinsicHeight
        }
        assertTrue("$heights", heights[1] > heights[0])
    }

    @Config(shadows = [PartialUpdates::class])
    @Test fun everySecondOnlyTheNumbersAreSent() {
        val context = RuntimeEnvironment.getApplication()
        val manager = shadowOf(AppWidgetManager.getInstance(context))
        val id = manager.createWidget(TrafficWidgetProvider::class.java, R.layout.widget_big_dot)
        val small = manager.createWidget(SmallWidgetProvider::class.java, R.layout.widget_small_dot)
        TrafficWidgetProvider.publish(context, VpnStatus.DISCONNECTED)
        TrafficWidgetProvider.publish(context, VpnStatus.CONNECTED, TrafficSample(1024, 2048, 64, 128))
        TrafficWidgetProvider.publish(context, VpnStatus.CONNECTED, TrafficSample(1024, 4096, 64, 2048))
        val view = manager.getViewFor(id)
        assertTrue(view.findViewById<View>(R.id.traffic_download_speed).contentDescription
            .endsWith("${TrafficSample.formatBytes(2048)}/s"))
        assertEquals(context.getString(R.string.quick_settings_tile_status_connected),
            view.findViewById<View>(R.id.traffic_status).contentDescription)
        assertEquals(context.getString(R.string.traffic_stop_vpn),
            view.findViewById<View>(R.id.traffic_action).contentDescription)
        val clock = manager.getViewFor(small).findViewById<View>(R.id.widget_clock)
        assertEquals(View.VISIBLE, clock.visibility)
        assertTrue(clock.contentDescription.matches(Regex("00:00:\\d\\d")))
    }

    @Test fun theRingCountsAMinuteAndStartsOver() {
        assertEquals(listOf(0, 1, 59, 60, 1),
            listOf(0L, 1L, 59L, 60L, 61L).map(SecondRing::red))
    }

    @Test fun smallWidgetShowsTheButtonAndTheTime() {
        val context = RuntimeEnvironment.getApplication()
        val manager = shadowOf(AppWidgetManager.getInstance(context))
        val id = manager.createWidget(SmallWidgetProvider::class.java, R.layout.widget_small_dot)
        for ((status, caption) in listOf(
            VpnStatus.DISCONNECTED to R.string.widget_small_off,
            VpnStatus.CONNECTING to R.string.widget_small_wait,
            VpnStatus.CONNECTED to null,
        )) {
            TrafficWidgetProvider.publish(context, status)
            val view = manager.getViewFor(id)
            layOut(view, 110 to 110)
            val time = view.findViewById<View>(R.id.widget_time)
            val text = view.findViewById<View>(R.id.widget_caption)
            assertEquals(if (caption == null) View.VISIBLE else View.GONE, time.visibility)
            assertEquals(if (caption == null) View.GONE else View.VISIBLE, text.visibility)
            caption?.let { assertEquals(context.getString(it), text.contentDescription) }
            val action = view.findViewById<View>(R.id.traffic_action)
            assertTrue("${action.width}x${action.height}", action.width >= 48 && action.height >= 48)
            assertEquals(status != VpnStatus.CONNECTING, action.isEnabled)
        }
    }

    private fun layOut(view: View, size: Pair<Int, Int>) {
        view.measure(
            View.MeasureSpec.makeMeasureSpec(size.first, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(size.second, View.MeasureSpec.EXACTLY),
        )
        view.layout(0, 0, view.measuredWidth, view.measuredHeight)
    }

    private fun assertContentFits(view: View, status: VpnStatus, scenario: String) {
        val context = view.context
        val action = view.findViewById<View>(R.id.traffic_action)
        assertTrue("$scenario ${action.width}x${action.height}", action.width >= 48 && action.height >= 48)
        assertTrue(action.contentDescription.isNotEmpty())
        val busy = status == VpnStatus.CONNECTING || status == VpnStatus.DISCONNECTING
        assertEquals(!busy, action.isEnabled)
        assertTrue(view.findViewById<View>(R.id.traffic_download_speed).contentDescription
            .startsWith(context.getString(R.string.traffic_download)))
        assertTrue(view.findViewById<View>(R.id.traffic_upload_speed).contentDescription
            .startsWith(context.getString(R.string.traffic_upload)))
        for (textId in listOf(
            R.id.traffic_title, R.id.traffic_status,
            R.id.traffic_download_label, R.id.traffic_download_speed,
            R.id.traffic_upload_label, R.id.traffic_upload_speed,
        )) {
            val text = view.findViewById<ImageView>(textId)
            val message = "$scenario $status ${context.resources.getResourceEntryName(textId)}"
            // Shrunk to its column as a whole, never cut, and still legible.
            assertTrue("$message is ${text.width}x${text.height}", text.width > 0 && text.height >= 7)
            val picture = text.drawable
            assertEquals("$message keeps its proportions", picture.intrinsicWidth.toFloat() / picture.intrinsicHeight,
                text.width.toFloat() / text.height, picture.intrinsicWidth.toFloat() / picture.intrinsicHeight * .15f)
            val container = view.findViewById<ViewGroup>(R.id.traffic_data)
            val bounds = Rect(0, 0, text.width, text.height)
            container.offsetDescendantRectToMyCoords(text, bounds)
            assertTrue("$message exceeds its section: $bounds",
                Rect(0, 0, container.width, container.height).contains(bounds))
        }
    }
}
