package moe.rukamori.archivetune.utils

import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import kotlinx.coroutines.flow.MutableStateFlow
import java.io.File
import kotlin.concurrent.thread

/**
 * Compose's desktop `isSystemInDarkTheme()` does not read the Linux desktop setting, so the app
 * stayed light while KDE/GTK switched to dark (only the native title bar changed). Resolve the
 * theme from the desktop configuration on Linux and keep Compose's implementation elsewhere.
 */
private val isLinux: Boolean by lazy {
    System.getProperty("os.name", "").lowercase().contains("linux")
}

private val linuxThemeState by lazy {
    val initial = runCatching { detectLinuxDarkTheme() }.getOrDefault(false)
    val state = MutableStateFlow(initial)
    // KDE writes the new scheme to kdeglobals when the user switches; poll it so an open
    // window follows the desktop (the native title bar already did).
    thread(isDaemon = true, name = "archivetune-linux-theme") {
        var last = initial
        while (true) {
            try {
                Thread.sleep(2_000L)
                val next = runCatching { detectLinuxDarkTheme() }.getOrDefault(last)
                if (next != last) {
                    last = next
                    state.value = next
                }
            } catch (_: InterruptedException) {
                return@thread
            }
        }
    }
    state
}

@Composable
fun isSystemInDarkTheme(): Boolean {
    if (!isLinux) {
        return androidx.compose.foundation.isSystemInDarkTheme()
    }
    val dark by linuxThemeState.collectAsState()
    return dark
}

private fun detectLinuxDarkTheme(): Boolean {
    System.getenv("ARCHIVETUNE_DARK_MODE")?.let { value ->
        return value.equals("1", true) ||
            value.equals("true", true) ||
            value.equals("dark", true)
    }

    System.getenv("GTK_THEME")?.let { theme ->
        if (theme.contains("dark", ignoreCase = true)) return true
    }

    val configHome =
        System.getenv("XDG_CONFIG_HOME")?.takeIf { it.isNotBlank() }
            ?: (System.getProperty("user.home", ".") + "/.config")

    // Plasma 6 keeps the active scheme and its window background in kdeglobals; the defaults
    // file is used when the user has not overridden them.
    kdeIsDark(File(configHome, "kdeglobals"))?.let { return it }
    kdeIsDark(File(configHome, "kdedefaults/kdeglobals"))?.let { return it }

    // GTK-based desktops (and Plasma's GTK integration).
    gtkIsDark(File(configHome, "gtk-3.0/settings.ini"))?.let { return it }
    gtkIsDark(File(configHome, "gtk-4.0/settings.ini"))?.let { return it }

    return false
}

private fun kdeIsDark(file: File): Boolean? {
    if (!file.isFile) return null

    var section = ""
    var scheme: String? = null
    var windowBackground: String? = null

    file.forEachLine { raw ->
        val line = raw.trim()
        when {
            line.startsWith("[") && line.endsWith("]") -> section = line.substring(1, line.length - 1)
            line.isEmpty() || line.startsWith("#") -> Unit
            line.contains('=') -> {
                val key = line.substringBefore('=').trim()
                val value = line.substringAfter('=').trim()
                if (section == "General" && key == "ColorScheme") scheme = value
                if (section == "Colors:Window" && key == "BackgroundNormal") windowBackground = value
            }
        }
    }

    windowBackground?.let { value ->
        val channels = value.split(',').mapNotNull { it.trim().toIntOrNull() }
        if (channels.size >= 3) {
            val luminance =
                (0.2126 * channels[0] + 0.7152 * channels[1] + 0.0722 * channels[2]) / 255.0
            return luminance < 0.5
        }
    }

    scheme?.let { return it.contains("dark", ignoreCase = true) }
    return null
}

private fun gtkIsDark(file: File): Boolean? {
    if (!file.isFile) return null

    var preferDark: Boolean? = null
    var themeName: String? = null

    file.forEachLine { raw ->
        val line = raw.trim()
        if (line.startsWith("gtk-application-prefer-dark-theme")) {
            val value = line.substringAfter('=').trim()
            preferDark = value.equals("1", true) || value.equals("true", true)
        } else if (line.startsWith("gtk-theme-name")) {
            themeName = line.substringAfter('=').trim().trim('"')
        }
    }

    if (preferDark == true) return true
    themeName?.let { if (it.contains("dark", ignoreCase = true)) return true }
    if (preferDark == false) return false
    return null
}
