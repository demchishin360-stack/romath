package net.yuandev.onexray.widget

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Typeface
import android.util.TypedValue
import androidx.core.content.res.ResourcesCompat
import net.yuandev.onexray.R
import kotlin.math.ceil

/**
 * Text in the dot face as a picture: launchers refuse an app's own fonts. It is
 * white, and the widget colors it, so one picture serves both themes.
 */
object DotText {
    private var face: Typeface? = null

    fun draw(context: Context, text: String, size: Float): Bitmap {
        val metrics = context.resources.displayMetrics
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.WHITE
            textSize = TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_SP, size, metrics)
            typeface = face ?: ResourcesCompat.getFont(context, R.font.romath_dot).also { face = it }
        }
        val font = paint.fontMetrics
        val bitmap = Bitmap.createBitmap(
            metrics,
            ceil(paint.measureText(text)).toInt().coerceAtLeast(1),
            ceil(font.descent - font.ascent).toInt().coerceAtLeast(1),
            Bitmap.Config.ARGB_8888,
        )
        Canvas(bitmap).drawText(text, 0f, -font.ascent, paint)
        return bitmap
    }
}
