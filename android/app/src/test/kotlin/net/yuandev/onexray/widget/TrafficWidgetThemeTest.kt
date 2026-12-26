package net.yuandev.onexray.widget

import android.app.Application
import android.appwidget.AppWidgetManager
import android.graphics.Bitmap
import android.view.View
import android.widget.ImageView
import android.widget.TextView
import net.yuandev.onexray.R
import net.yuandev.onexray.pigeon.VpnStatus
import net.yuandev.onexray.vpn.TrafficSample
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import java.io.File

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [29, 34], application = Application::class, qualifiers = "notnight")
class TrafficWidgetThemeTest {
    @Test
    fun classicLookFollowsThemeWithoutAnotherProviderUpdate() {
        val context = RuntimeEnvironment.getApplication()
        val manager = shadowOf(AppWidgetManager.getInstance(context))
        val id = manager.createWidget(TrafficWidgetProvider::class.java, R.layout.widget_big_dot)
        for (status in VpnStatus.entries) {
            val sample = if (status == VpnStatus.CONNECTED) TrafficSample(1024, 2048, 64, 128) else null
            TrafficWidgetProvider.publish(context, status, sample)
            // Launcher reapplies its cached RemoteViews after a theme change.
            for (night in listOf("+notnight", "+night", "+notnight")) {
                RuntimeEnvironment.setQualifiers(night)
                manager.reconstructWidgetViewAsIfPhoneWasRotated(id)
                assertEquals(context.getColor(R.color.widget_ink),
                    color(manager.getViewFor(id), R.id.traffic_title))
            }
        }
    }

    @Test
    fun chosenLookColorsBothWidgets() {
        val context = RuntimeEnvironment.getApplication()
        val folder = File(context.filesDir, WidgetLook.FOLDER).apply { mkdirs() }
        for (kind in listOf("off", "wait", "on", "back")) for (side in listOf("light", "dark")) {
            File(folder, "x-$kind-$side.png").outputStream().use {
                Bitmap.createBitmap(4, 4, Bitmap.Config.ARGB_8888).compress(Bitmap.CompressFormat.PNG, 100, it)
            }
        }
        // Dart writes unsigned ARGB values.
        fun side(ink: Long) = """{"back":0,"ink":$ink,"dim":2,"on":3,"off":4}"""
        File(folder, "look.json").writeText(
            """{"name":"x","material":true,"light":${side(0xFF112233)},"dark":${side(0xFF445566)}}""",
        )
        try {
            val manager = shadowOf(AppWidgetManager.getInstance(context))
            val big = manager.createWidget(TrafficWidgetProvider::class.java, R.layout.widget_big_dot)
            val small = manager.createWidget(SmallWidgetProvider::class.java, R.layout.widget_small_dot)
            TrafficWidgetProvider.publish(context, VpnStatus.CONNECTING)
            assertEquals(0xFF112233.toInt(), color(manager.getViewFor(big), R.id.traffic_title))
            assertEquals(0xFF112233.toInt(), color(manager.getViewFor(small), R.id.widget_caption))
        } finally {
            folder.deleteRecursively()
        }
    }

    @Test
    fun damagedLookFallsBackToClassic() {
        val context = RuntimeEnvironment.getApplication()
        val folder = File(context.filesDir, WidgetLook.FOLDER).apply { mkdirs() }
        try {
            assertNull(WidgetLook.read(context))
            File(folder, "look.json").writeText("{")
            assertNull(WidgetLook.read(context))
        } finally {
            folder.deleteRecursively()
        }
    }

    private fun color(view: View, id: Int): Int = when (val text = view.findViewById<View>(id)) {
        is TextView -> text.currentTextColor
        else -> (text as ImageView).imageTintList!!.defaultColor
    }
}
