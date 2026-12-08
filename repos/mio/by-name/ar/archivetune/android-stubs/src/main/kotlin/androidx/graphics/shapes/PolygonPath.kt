package androidx.graphics.shapes

import androidx.compose.ui.graphics.Path

// Android-only toPath() conversion for graphics-shapes; upstream immediately calls asComposePath().
class PlatformPath(private val composePath: Path) {
    fun asComposePath(): Path = composePath
}

private fun List<Cubic>.toComposePath(): Path =
    Path().apply {
        if (isEmpty()) return@apply
        val first = first()
        moveTo(first.anchor0X, first.anchor0Y)
        for (c in this@toComposePath) {
            cubicTo(c.control0X, c.control0Y, c.control1X, c.control1Y, c.anchor1X, c.anchor1Y)
        }
        close()
    }

fun RoundedPolygon.toPath(): PlatformPath = PlatformPath(cubics.toComposePath())

fun Morph.toPath(progress: Float = 0f): PlatformPath = PlatformPath(asCubics(progress).toComposePath())
