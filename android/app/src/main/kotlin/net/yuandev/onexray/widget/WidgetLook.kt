package net.yuandev.onexray.widget

import android.content.Context
import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.drawable.Icon
import android.os.Build
import android.widget.RemoteViews
import android.util.Log
import org.json.JSONObject
import java.io.File

/**
 * Colors and pictures the app drew for its current look. Null until the look
 * first changes: the layouts already show the classic one.
 */
class WidgetLook private constructor(
    private val folder: File,
    private val name: String,
    val material: Boolean,
    /** Where the ring shape has its 60 dots, as x, y pairs in a 216 square. */
    val dots: FloatArray?,
    private val light: JSONObject,
    private val dark: JSONObject,
) {
    fun picture(context: Context, views: RemoteViews, id: Int, kind: String) {
        val day = bitmap(kind, "light") ?: return
        val night = bitmap(kind, "dark") ?: return
        if (Build.VERSION.SDK_INT >= 31) {
            // The host picks the side, so a cached widget follows the theme.
            views.setIcon(id, "setImageIcon", Icon.createWithBitmap(day), Icon.createWithBitmap(night))
        } else {
            views.setImageViewBitmap(id, if (isNight(context)) night else day)
        }
    }

    fun color(context: Context, views: RemoteViews, id: Int, method: String, key: String) {
        val day = light.getLong(key).toInt()
        val night = dark.getLong(key).toInt()
        if (Build.VERSION.SDK_INT >= 31) views.setColorInt(id, method, day, night)
        else views.setInt(id, method, if (isNight(context)) night else day)
    }

    private fun bitmap(kind: String, side: String): Bitmap? =
        BitmapFactory.decodeFile(File(folder, "$name-$kind-$side.png").path)

    private fun isNight(context: Context) =
        context.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK ==
            Configuration.UI_MODE_NIGHT_YES

    companion object {
        const val FOLDER = "widget_look"

        fun read(context: Context): WidgetLook? {
            val folder = File(context.filesDir, FOLDER)
            val file = File(folder, "look.json")
            if (!file.exists()) return null
            return try {
                val json = JSONObject(file.readText())
                WidgetLook(
                    folder, json.getString("name"), json.getBoolean("material"),
                    json.optJSONArray("dots")?.let { list ->
                        FloatArray(list.length()) { list.getDouble(it).toFloat() }
                    },
                    json.getJSONObject("light"), json.getJSONObject("dark"),
                )
            } catch (error: Exception) {
                Log.w("WidgetLook", "Read widget look failed", error)
                null
            }
        }
    }
}
