package com.valentinilk.shimmer

import androidx.compose.animation.core.InfiniteRepeatableSpec
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.BlendMode
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import kotlin.math.cos
import kotlin.math.sin

/*
 * com.valentinilk.shimmer:compose-shimmer is built against a newer Compose Multiplatform than
 * the port pins (it forces compose-ui 1.12.0 / kotlin-stdlib-common 2.4.20, incompatible with
 * the port's Compose), so it cannot be used as a real dependency here. This is a small
 * reimplementation of the pieces upstream uses: the theme type, the composition local and a
 * real shimmer modifier. Leaving the modifier as a no-op made every loading placeholder an
 * opaque onSurface block (solid black in light mode), which is what looked broken.
 */
data class ShimmerTheme(
    val animationSpec: InfiniteRepeatableSpec<Float> =
        infiniteRepeatable(
            animation = tween(durationMillis = 1500, easing = LinearEasing),
            repeatMode = RepeatMode.Restart,
        ),
    val blendMode: BlendMode = BlendMode.DstIn,
    val rotation: Float = 15f,
    val shaderColors: List<Color> =
        listOf(
            Color.White.copy(alpha = 0.25f),
            Color.White.copy(alpha = 1.00f),
            Color.White.copy(alpha = 0.25f),
        ),
    val shaderColorStops: List<Float>? = listOf(0f, 0.5f, 1f),
    val shimmerWidth: Dp = 400.dp,
)

val defaultShimmerTheme: ShimmerTheme = ShimmerTheme()

val LocalShimmerTheme = staticCompositionLocalOf { defaultShimmerTheme }

/**
 * Masks the content with a moving gradient. With the default [BlendMode.DstIn] only the gradient's
 * alpha matters, so the placeholder stays faint and a brighter band sweeps across it.
 */
@Composable
fun Modifier.shimmer(theme: ShimmerTheme = LocalShimmerTheme.current): Modifier {
    val transition = rememberInfiniteTransition(label = "shimmer")
    val progress by
        transition.animateFloat(
            initialValue = 0f,
            targetValue = 1f,
            animationSpec = theme.animationSpec,
            label = "shimmerProgress",
        )

    return graphicsLayer { compositingStrategy = CompositingStrategy.Offscreen }.drawWithContent {
        drawContent()

        val band = theme.shimmerWidth.toPx()
        val travel = size.width + band * 2f
        val x = -band + travel * progress
        val angle = Math.toRadians(theme.rotation.toDouble())
        val start = Offset(x, size.height / 2f)
        val end = Offset(x + cos(angle).toFloat() * band, size.height / 2f + sin(angle).toFloat() * band)
        val stops = theme.shaderColorStops
        val brush =
            if (stops != null && stops.size == theme.shaderColors.size) {
                Brush.linearGradient(
                    colorStops = stops.zip(theme.shaderColors).toTypedArray(),
                    start = start,
                    end = end,
                )
            } else {
                Brush.linearGradient(
                    colors = theme.shaderColors,
                    start = start,
                    end = end,
                )
            }

        drawRect(brush = brush, blendMode = theme.blendMode)
    }
}
