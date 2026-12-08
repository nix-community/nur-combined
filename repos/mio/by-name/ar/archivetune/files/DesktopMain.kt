package moe.rukamori.archivetune

import androidx.activity.compose.BackDispatcher
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.automirrored.filled.List
import androidx.compose.material.icons.filled.Clear
import androidx.compose.material.icons.filled.Home
import androidx.compose.material.icons.filled.Search
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material.icons.filled.Star
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.input.key.KeyEvent
import androidx.compose.ui.input.key.KeyEventType
import androidx.compose.ui.input.key.isCtrlPressed
import androidx.compose.ui.input.key.isMetaPressed
import androidx.compose.ui.input.key.key
import androidx.compose.ui.input.key.onKeyEvent
import androidx.compose.ui.input.key.type
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Window
import androidx.compose.ui.window.application
import androidx.compose.ui.window.rememberWindowState
import androidx.compose.ui.zIndex
import androidx.datastore.preferences.DesktopPreferenceStore
import androidx.hilt.navigation.compose.getGlobalMusicDatabase
import androidx.hilt.navigation.compose.hiltViewModel
import androidx.navigation.NavHostController
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import androidx.navigation.compose.currentBackStackEntryAsState
import androidx.navigation.compose.rememberNavController
import dev.chrisbanes.haze.HazeState
import moe.rukamori.archivetune.constants.*
import moe.rukamori.archivetune.db.MusicDatabase
import moe.rukamori.archivetune.innertube.YouTube
import moe.rukamori.archivetune.innertube.models.YouTubeLocale
import moe.rukamori.archivetune.paxsenix.PaxsenixLyrics
import moe.rukamori.archivetune.playback.PlayerConnection
import moe.rukamori.archivetune.ui.component.BottomSheetMenu
import moe.rukamori.archivetune.ui.component.BottomSheetPage
import moe.rukamori.archivetune.ui.component.BottomSheetPageState
import moe.rukamori.archivetune.ui.component.BottomSheetState
import moe.rukamori.archivetune.ui.component.LocalBottomSheetPageState
import moe.rukamori.archivetune.ui.component.LocalMenuState
import moe.rukamori.archivetune.ui.component.MenuState
import moe.rukamori.archivetune.ui.component.rememberBottomSheetState
import moe.rukamori.archivetune.ui.player.BottomSheetPlayer
import moe.rukamori.archivetune.ui.screens.ExploreScreen
import moe.rukamori.archivetune.ui.screens.Screens
import moe.rukamori.archivetune.ui.screens.navigationBuilder
import moe.rukamori.archivetune.ui.screens.search.OnlineSearchScreen
import moe.rukamori.archivetune.ui.screens.search.onlineSearchResultRoute
import moe.rukamori.archivetune.ui.screens.settings.DarkMode
import moe.rukamori.archivetune.ui.screens.settings.ThemePalettes
import moe.rukamori.archivetune.ui.theme.ArchiveTuneTheme
import moe.rukamori.archivetune.ui.theme.DefaultThemeColor
import moe.rukamori.archivetune.ui.theme.ThemeSeedPalette
import moe.rukamori.archivetune.ui.theme.ThemeSeedPaletteCodec
import moe.rukamori.archivetune.utils.isSystemInDarkTheme
import moe.rukamori.archivetune.utils.rememberEnumPreference
import moe.rukamori.archivetune.utils.rememberPreference
import moe.rukamori.archivetune.viewmodels.HomeViewModel
import java.util.Locale

private data class NavTab(
    val label: String,
    val route: String,
    val icon: @Composable () -> Unit,
)

private val DesktopNavTabs = listOf(
    NavTab("Home", Screens.Home.route) { Icon(Icons.Filled.Home, contentDescription = "Home") },
    NavTab("Search", Screens.Search.route) { Icon(Icons.Filled.Search, contentDescription = "Search") },
    NavTab("Explore", "explore") { Icon(Icons.Filled.Star, contentDescription = "Explore") },
    NavTab("Library", Screens.Library.route) { Icon(Icons.AutoMirrored.Filled.List, contentDescription = "Library") },
    NavTab("History", "history") { Icon(painterResource(R.drawable.history), contentDescription = "History") },
    NavTab("Settings", "settings") { Icon(Icons.Filled.Settings, contentDescription = "Settings") },
)

private val LibraryRoutePrefixes = listOf(
    "album/", "artist/", "playlist/", "auto_playlist/", "local_playlist/", "online_playlist/", "spotify_playlist/",
)

private fun selectedTabIndex(currentRoute: String, isSearchActive: Boolean): Int = when {
    currentRoute == Screens.Search.route || currentRoute.startsWith("search/") || isSearchActive -> 1
    currentRoute in setOf("explore", Screens.MoodAndGenres.route, "new_release", "charts_screen") -> 2
    currentRoute in setOf(Screens.Library.route, "local_songs", "stats") ||
        LibraryRoutePrefixes.any(currentRoute::startsWith) -> 3
    currentRoute == "history" -> 4
    currentRoute in setOf("settings", "account") ||
        currentRoute.startsWith("settings/") || currentRoute.startsWith("login") -> 5
    currentRoute in setOf(Screens.Home.route, "news") ||
        currentRoute.startsWith("view_news") || currentRoute.startsWith("year_in_music") -> 0
    else -> -1
}

private fun handleDesktopKeyEvent(
    keyEvent: KeyEvent,
    isSearchActive: Boolean,
    onOpenSearch: () -> Unit,
    onCloseSearch: () -> Unit,
    playerConnection: PlayerConnection,
    navController: NavHostController,
    bottomSheetPageState: BottomSheetPageState,
    menuState: MenuState,
    playerBottomSheetState: BottomSheetState,
    lastVolume: () -> Float,
    setLastVolume: (Float) -> Unit,
): Boolean {
    if (keyEvent.type != KeyEventType.KeyDown) return false
    if ((keyEvent.isCtrlPressed || keyEvent.isMetaPressed) && (keyEvent.key == Key.F || keyEvent.key == Key.K)) {
        onOpenSearch()
        return true
    }

    val player = playerConnection.player
    fun seekBy(deltaMs: Long) {
        val dur = player.duration.takeIf { it > 0 } ?: Long.MAX_VALUE
        player.seekTo((player.currentPosition + deltaMs).coerceIn(0L, dur))
    }

    return when (keyEvent.key) {
        Key.Escape -> when {
            BackDispatcher.handleBack() -> true
            isSearchActive -> { onCloseSearch(); true }
            bottomSheetPageState.isVisible -> { bottomSheetPageState.dismiss(); true }
            menuState.isVisible -> { menuState.dismiss(); true }
            playerBottomSheetState.isExpanded -> { playerBottomSheetState.collapseSoft(); true }
            navController.previousBackStackEntry != null -> { navController.popBackStack(); true }
            else -> false
        }
        Key.MediaPlayPause -> { player.togglePlayPause(); true }
        Key.MediaPlay -> { player.play(); true }
        Key.MediaPause -> { player.pause(); true }
        Key.MediaNext, Key.MediaSkipForward -> { player.seekToNext(); true }
        Key.MediaPrevious, Key.MediaSkipBackward -> { player.seekToPrevious(); true }
        Key.MediaStop -> { player.stop(); true }
        else -> if (isSearchActive) false else when (keyEvent.key) {
            Key.Spacebar, Key.K -> { player.togglePlayPause(); true }
            Key.DirectionLeft -> { seekBy(-5_000L); true }
            Key.DirectionRight -> { seekBy(5_000L); true }
            Key.J -> { seekBy(-10_000L); true }
            Key.L -> { seekBy(10_000L); true }
            Key.DirectionUp -> { player.volume = (player.volume + 0.05f).coerceIn(0f, 1f); true }
            Key.DirectionDown -> { player.volume = (player.volume - 0.05f).coerceIn(0f, 1f); true }
            Key.M -> {
                if (player.volume > 0.01f) {
                    setLastVolume(player.volume)
                    player.volume = 0f
                } else {
                    player.volume = lastVolume().takeIf { it > 0.01f } ?: 1.0f
                }
                true
            }
            else -> false
        }
    }
}

private fun configureYouTubeLocale() {
    val defLocale = Locale.getDefault()
    val languageTag = defLocale.toLanguageTag().replace("-Hant", "")
    val defaultGl = defLocale.country.takeIf { it in CountryCodeToName } ?: "US"
    val defaultHl = defLocale.language.takeIf { it in LanguageCodeToName }
        ?: languageTag.takeIf { it in LanguageCodeToName }
        ?: "en"

    val prefs = DesktopPreferenceStore.currentPreferences
    YouTube.locale = YouTubeLocale(
        gl = prefs[ContentCountryKey]?.takeIf { it != SYSTEM_DEFAULT } ?: defaultGl,
        hl = prefs[ContentLanguageKey]?.takeIf { it != SYSTEM_DEFAULT } ?: defaultHl,
    )
    if (prefs[UseLoginForBrowse] != false) {
        YouTube.useLoginForBrowse = true
    }
}

fun main() {
    PaxsenixLyrics.setUserAgent("ArchiveTune", BuildConfig.VERSION_NAME)
    configureYouTubeLocale()

    application {
        val playerConnection = getGlobalPlayerConnection()
        val mediaMetadata by playerConnection.mediaMetadata.collectAsState()
        val isPlayerActive = mediaMetadata != null

        val windowTitle = remember(mediaMetadata) {
            val meta = mediaMetadata ?: return@remember "ArchiveTune"
            val artist = meta.artists.joinToString(", ") { it.name }.takeIf { it.isNotBlank() }
            if (artist != null) "${meta.title} • $artist — ArchiveTune" else "${meta.title} — ArchiveTune"
        }

        var isSearchActive by remember { mutableStateOf(false) }

        Window(
            onCloseRequest = {
                playerConnection.service.player.release()
                exitApplication()
            },
            title = windowTitle,
            icon = painterResource("mipmap-xxxhdpi/ic_launcher.png"),
            state = rememberWindowState(width = 1200.dp, height = 800.dp),
        ) {
            val darkTheme by rememberEnumPreference(DarkModeKey, defaultValue = DarkMode.AUTO)
            val pureBlackEnabled by rememberPreference(PureBlackKey, defaultValue = false)
            val systemDark = isSystemInDarkTheme()
            val useDarkTheme = if (darkTheme == DarkMode.AUTO) systemDark else darkTheme == DarkMode.ON
            val pureBlack = pureBlackEnabled && useDarkTheme

            val enableDynamicTheme by rememberPreference(DynamicThemeKey, defaultValue = true)
            val customThemeColorValue by rememberPreference(CustomThemeColorKey, defaultValue = "default")
            val disableAnimations by rememberPreference(DisableAnimationsKey, defaultValue = false)
            val fontPreference by rememberEnumPreference(FontPreferenceKey, defaultValue = AppFontPreference.DEFAULT)
            val customFontUri by rememberPreference(CustomFontUriKey, defaultValue = "")

            val customThemeSeedPalette = remember(customThemeColorValue) {
                when {
                    customThemeColorValue.startsWith("#") -> null
                    customThemeColorValue.startsWith("seedPalette:") ->
                        ThemeSeedPaletteCodec.decodeFromPreference(customThemeColorValue)
                    else -> ThemePalettes.findById(customThemeColorValue)?.let {
                        ThemeSeedPalette(it.primary, it.secondary, it.tertiary, it.neutral)
                    }
                }
            }
            val customThemeColor = remember(customThemeColorValue, customThemeSeedPalette) {
                if (customThemeColorValue.startsWith("#")) {
                    runCatching { Color(android.graphics.Color.parseColor(customThemeColorValue)) }
                        .getOrDefault(DefaultThemeColor)
                } else {
                    customThemeSeedPalette?.primary ?: DefaultThemeColor
                }
            }
            val themeColor = if (enableDynamicTheme) DefaultThemeColor else customThemeColor

            val navController = rememberNavController()
            val currentBackStackEntry by navController.currentBackStackEntryAsState()
            val currentRoute = currentBackStackEntry?.destination?.route ?: Screens.Home.route
            val selectedItem = selectedTabIndex(currentRoute, isSearchActive)

            val homeScrollBehavior = TopAppBarDefaults.enterAlwaysScrollBehavior()
            val libraryScrollBehavior = TopAppBarDefaults.enterAlwaysScrollBehavior()
            val homeViewModel: HomeViewModel = hiltViewModel()

            val menuState = remember { MenuState() }
            val bottomSheetPageState = remember { BottomSheetPageState() }
            var lastVolume by remember { mutableStateOf(1f) }

            val navBarHeight = 80.dp
            val miniPlayerHeight = 70.dp

            BoxWithConstraints(modifier = Modifier.fillMaxSize()) {
                val playerBottomSheetState = rememberBottomSheetState(
                    dismissedBound = 0.dp,
                    collapsedBound = navBarHeight + miniPlayerHeight,
                    expandedBound = maxHeight,
                )

                LaunchedEffect(mediaMetadata) {
                    if (mediaMetadata != null && playerBottomSheetState.isDismissed) {
                        playerBottomSheetState.collapseSoft()
                    } else if (mediaMetadata == null && !playerBottomSheetState.isDismissed) {
                        playerBottomSheetState.dismiss()
                    }
                }

                var searchQuery by remember { mutableStateOf("") }
                val searchFocusRequester = remember { FocusRequester() }
                fun submitSearch(query: String) {
                    if (query.isNotBlank()) {
                        isSearchActive = false
                        navController.navigate(onlineSearchResultRoute(query))
                    }
                }

                LaunchedEffect(isSearchActive) {
                    if (isSearchActive) searchFocusRequester.requestFocus()
                }

                val openSearchRequested =
                    currentBackStackEntry?.savedStateHandle?.getStateFlow("openSearch", false)?.collectAsState()?.value
                        ?: false
                LaunchedEffect(openSearchRequested) {
                    if (openSearchRequested) {
                        isSearchActive = true
                        currentBackStackEntry?.savedStateHandle?.set("openSearch", false)
                    }
                }

                val playerAwareBottomPadding =
                    navBarHeight + if (isPlayerActive && !playerBottomSheetState.isDismissed) miniPlayerHeight else 0.dp

                CompositionLocalProvider(
                    LocalPlayerConnection provides playerConnection,
                    LocalDatabase provides (getGlobalMusicDatabase() as MusicDatabase),
                    LocalPlayerAwareWindowInsets provides WindowInsets(bottom = playerAwareBottomPadding),
                    LocalDownloadUtil provides getGlobalDownloadUtil(),
                    LocalSyncUtils provides getGlobalSyncUtils(),
                    LocalMenuState provides menuState,
                    LocalBottomSheetPageState provides bottomSheetPageState,
                    LocalAnimationsDisabled provides disableAnimations,
                ) {
                    ArchiveTuneTheme(
                        darkTheme = useDarkTheme,
                        pureBlack = pureBlack,
                        themeColor = themeColor,
                        seedPalette = if (!enableDynamicTheme) customThemeSeedPalette else null,
                        disableAnimations = disableAnimations,
                        fontPreference = fontPreference,
                        customFontUri = customFontUri,
                    ) {
                        val rootBackground = if (pureBlack) Color.Black else MaterialTheme.colorScheme.surface
                        LaunchedEffect(rootBackground) {
                            window.background = java.awt.Color(rootBackground.toArgb())
                        }
                        Surface(
                            modifier = Modifier.fillMaxSize(),
                            color = rootBackground,
                        ) {
                            Box(
                                modifier = Modifier
                                    .fillMaxSize()
                                    .onKeyEvent { keyEvent ->
                                        handleDesktopKeyEvent(
                                            keyEvent = keyEvent,
                                            isSearchActive = isSearchActive,
                                            onOpenSearch = { isSearchActive = true },
                                            onCloseSearch = { isSearchActive = false },
                                            playerConnection = playerConnection,
                                            navController = navController,
                                            bottomSheetPageState = bottomSheetPageState,
                                            menuState = menuState,
                                            playerBottomSheetState = playerBottomSheetState,
                                            lastVolume = { lastVolume },
                                            setLastVolume = { lastVolume = it },
                                        )
                                    },
                            ) {
                                NavHost(
                                    navController = navController,
                                    startDestination = Screens.Home.route,
                                    modifier = Modifier.fillMaxSize(),
                                ) {
                                    navigationBuilder(
                                        navController = navController,
                                        scrollBehavior = homeScrollBehavior,
                                        homeViewModel = homeViewModel,
                                        latestVersionName = { "" },
                                        libraryScrollBehavior = libraryScrollBehavior,
                                    )
                                    composable("explore") { ExploreScreen(navController) }
                                }

                                BottomSheetPlayer(
                                    state = playerBottomSheetState,
                                    navController = navController,
                                    hazeState = remember { HazeState() },
                                    pureBlack = pureBlack,
                                )

                                if (playerBottomSheetState.progress > 0.05f && !isSearchActive) {
                                    val returnAlpha = ((playerBottomSheetState.progress - 0.05f) / 0.95f).coerceIn(0f, 1f)
                                    FilledTonalIconButton(
                                        onClick = { playerBottomSheetState.collapseSoft() },
                                        enabled = playerBottomSheetState.progress >= 0.5f,
                                        modifier = Modifier
                                            .align(Alignment.TopStart)
                                            .padding(top = 16.dp, start = 16.dp)
                                            .graphicsLayer { alpha = returnAlpha }
                                            .zIndex(20f),
                                        colors = IconButtonDefaults.filledTonalIconButtonColors(
                                            containerColor = (if (pureBlack) Color(0xFF1E1E1E) else MaterialTheme.colorScheme.surfaceContainerHigh).copy(alpha = 0.85f),
                                            contentColor = MaterialTheme.colorScheme.onSurface,
                                        ),
                                    ) {
                                        Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = "Return to main screen")
                                    }
                                }

                                val navSlideOffset = navBarHeight * playerBottomSheetState.progress.coerceIn(0f, 1f)
                                NavigationBar(
                                    modifier = Modifier
                                        .align(Alignment.BottomCenter)
                                        .offset { IntOffset(0, navSlideOffset.roundToPx()) },
                                ) {
                                    DesktopNavTabs.forEachIndexed { index, tab ->
                                        NavigationBarItem(
                                            icon = tab.icon,
                                            label = { Text(tab.label) },
                                            selected = selectedItem == index,
                                            onClick = {
                                                if (currentRoute != tab.route) {
                                                    navController.navigate(tab.route) {
                                                        popUpTo(Screens.Home.route) { saveState = true }
                                                        launchSingleTop = true
                                                        restoreState = true
                                                    }
                                                } else if (tab.route == Screens.Search.route) {
                                                    isSearchActive = true
                                                }
                                            },
                                        )
                                    }
                                }

                                if (isSearchActive) {
                                    Surface(
                                        modifier = Modifier.fillMaxSize().zIndex(5f),
                                        color = if (pureBlack) Color.Black else MaterialTheme.colorScheme.surface,
                                    ) {
                                        Column(modifier = Modifier.fillMaxSize()) {
                                            Row(
                                                modifier = Modifier.fillMaxWidth().padding(12.dp),
                                                verticalAlignment = Alignment.CenterVertically,
                                            ) {
                                                IconButton(onClick = { isSearchActive = false }) {
                                                    Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = "Back")
                                                }
                                                OutlinedTextField(
                                                    value = searchQuery,
                                                    onValueChange = { searchQuery = it },
                                                    modifier = Modifier
                                                        .weight(1f)
                                                        .padding(horizontal = 8.dp)
                                                        .focusRequester(searchFocusRequester)
                                                        .onKeyEvent { keyEvent ->
                                                            if (keyEvent.type == KeyEventType.KeyDown &&
                                                                (keyEvent.key == Key.Enter || keyEvent.key == Key.NumPadEnter) &&
                                                                searchQuery.isNotBlank()
                                                            ) {
                                                                submitSearch(searchQuery)
                                                                true
                                                            } else false
                                                        },
                                                    placeholder = { Text("Search songs, albums, artists...") },
                                                    singleLine = true,
                                                    keyboardOptions = KeyboardOptions(imeAction = ImeAction.Search),
                                                    keyboardActions = KeyboardActions(onSearch = { submitSearch(searchQuery) }),
                                                    trailingIcon = {
                                                        if (searchQuery.isNotEmpty()) {
                                                            IconButton(onClick = { searchQuery = "" }) {
                                                                Icon(Icons.Filled.Clear, contentDescription = "Clear")
                                                            }
                                                        }
                                                    },
                                                )
                                                Button(onClick = { submitSearch(searchQuery) }) {
                                                    Text("Search")
                                                }
                                            }
                                            OnlineSearchScreen(
                                                query = searchQuery,
                                                onQueryChange = { searchQuery = it.text },
                                                navController = navController,
                                                onSearch = ::submitSearch,
                                                onDismiss = { isSearchActive = false },
                                                pureBlack = pureBlack,
                                            )
                                        }
                                    }
                                }

                                BottomSheetMenu(
                                    state = menuState,
                                    modifier = Modifier.align(Alignment.BottomCenter),
                                )
                                BottomSheetPage(
                                    state = bottomSheetPageState,
                                    modifier = Modifier.align(Alignment.BottomCenter),
                                )
                            }
                        }
                    }
                }
            }
        }
    }
}
