package androidx.compose.material3

import android.content.Context

// Android 12+ wallpaper dynamic colour schemes do not exist on Compose Desktop.
fun dynamicDarkColorScheme(context: Context): ColorScheme = darkColorScheme()

fun dynamicLightColorScheme(context: Context): ColorScheme = lightColorScheme()
