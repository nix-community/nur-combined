package androidx.core.graphics

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color

inline fun createBitmap(
    width: Int,
    height: Int,
    config: Bitmap.Config = Bitmap.Config.ARGB_8888
): Bitmap = Bitmap.createBitmap(width, height, config)

inline fun Canvas.withTranslation(x: Float = 0f, y: Float = 0f, block: Canvas.() -> Unit) {
    val checkpoint = save()
    translate(x, y)
    try {
        block()
    } finally {
        restoreToCount(checkpoint)
    }
}

inline fun Canvas.withClip(clipPath: android.graphics.Path, block: Canvas.() -> Unit) {
    val checkpoint = save()
    try {
        block()
    } finally {
        restoreToCount(checkpoint)
    }
}

inline fun Canvas.withSave(block: Canvas.() -> Unit) {
    val checkpoint = save()
    try {
        block()
    } finally {
        restoreToCount(checkpoint)
    }
}

// android.graphics.Color is an int; androidx.core.graphics.toColorInt converts a
// compose/androidx Color back to it. The port only needs the compile surface.
inline fun androidx.compose.ui.graphics.Color.toColorInt(): Int = Color.argb(
    (alpha * 255.0f + 0.5f).toInt(),
    (red * 255.0f + 0.5f).toInt(),
    (green * 255.0f + 0.5f).toInt(),
    (blue * 255.0f + 0.5f).toInt(),
)

object ColorUtils {
    fun setAlphaComponent(color: Int, alpha: Int): Int = color

    fun compositeColors(foreground: Int, background: Int): Int = foreground

    fun calculateLuminance(color: Int): Double = 0.0

    fun calculateContrast(foreground: Int, background: Int): Double = 1.0

    fun blendARGB(color1: Int, color2: Int, ratio: Float): Int = color1

    fun RGBToHSL(r: Int, g: Int, b: Int, outHsl: FloatArray) {}
}

/* androidx.core's color helpers; upstream converts stored colour strings with toColorInt(). */
fun String.toColorInt(): Int = 0

fun Int.toColorString(): String = ""

fun Long.toColorInt(): Int = 0
