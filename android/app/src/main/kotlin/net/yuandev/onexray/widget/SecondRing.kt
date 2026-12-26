package net.yuandev.onexray.widget

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.sin

/**
 * One dot for every second of the current minute, to lie over the ring picture.
 * White: the view colors it.
 */
object SecondRing {
    private const val COUNT = 60
    private const val EXTENT = 216
    private const val RADIUS = 3.7f

    /** The classic look has a circle and no file to say so. */
    val circle = FloatArray(COUNT * 2) {
        val angle = it / 2 * 2 * PI / COUNT
        (EXTENT / 2 + 101.4 * if (it % 2 == 0) sin(angle) else -cos(angle)).toFloat()
    }

    /** The whole ring at the end of a minute, then it starts over. */
    fun red(seconds: Long): Int = if (seconds <= 0) 0 else ((seconds - 1) % COUNT).toInt() + 1

    fun draw(dots: FloatArray, red: Int): Bitmap {
        val bitmap = Bitmap.createBitmap(EXTENT, EXTENT, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.WHITE }
        for (i in 0 until minOf(red, dots.size / 2)) {
            canvas.drawCircle(dots[i * 2], dots[i * 2 + 1], RADIUS, paint)
        }
        return bitmap
    }
}
