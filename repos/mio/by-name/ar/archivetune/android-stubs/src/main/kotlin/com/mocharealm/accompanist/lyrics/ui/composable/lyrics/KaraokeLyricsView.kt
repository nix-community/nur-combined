package com.mocharealm.accompanist.lyrics.ui.composable.lyrics

import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.mocharealm.accompanist.lyrics.core.model.ISyncedLine
import com.mocharealm.accompanist.lyrics.core.model.SyncedLyrics
import com.mocharealm.accompanist.lyrics.core.model.karaoke.KaraokeLine
import com.mocharealm.accompanist.lyrics.core.model.synced.SyncedLine
import com.mocharealm.accompanist.lyrics.ui.composable.list.LyricsLazyListState

/*
 * Desktop implementation of KaraokeLyricsView rendering synchronized lyrics.
 */
@OptIn(ExperimentalFoundationApi::class)
@Composable
fun KaraokeLyricsView(
    listState: Any,
    lyrics: SyncedLyrics? = null,
    currentPosition: Any = 0L,
    onLineClicked: (ISyncedLine) -> Unit = {},
    onLinePressed: (ISyncedLine) -> Unit = {},
    textColor: Any = Any(),
    normalLineTextStyle: Any = Any(),
    accompanimentLineTextStyle: Any = Any(),
    phoneticTextStyle: Any = Any(),
    translationTextStyle: Any = Any(),
    blendMode: Any = Any(),
    useBlurEffect: Boolean = false,
    showTranslation: Boolean = false,
    showPhonetic: Boolean = false,
    offset: Any = 0f,
    keepAliveZone: Any = Any(),
    breathingDotsDefaults: Any? = null,
    anchorOffset: Any? = null,
    anchor: Any? = null,
    itemSpacing: Any = 0.dp,
    scrollAnimationSpec: Any? = null,
    modifier: Any = Any(),
) {
    val realListState = (listState as? LyricsLazyListState)?.lazyListState
        ?: listState as? LazyListState
        ?: rememberLazyListState()
    val realColor = textColor as? Color ?: MaterialTheme.colorScheme.onSurface
    val realStyle = normalLineTextStyle as? TextStyle ?: MaterialTheme.typography.titleMedium

    val lines = lyrics?.lines ?: emptyList()
    val activeIndex by remember(lyrics, currentPosition) {
        derivedStateOf {
            val pos = when (currentPosition) {
                is Function0<*> -> (currentPosition.invoke() as? Number)?.toInt() ?: 0
                is Number -> currentPosition.toInt()
                else -> 0
            }
            lyrics?.getCurrentFirstHighlightLineIndexByTime(pos) ?: -1
        }
    }

    LaunchedEffect(activeIndex) {
        if (activeIndex in lines.indices && !realListState.isScrollInProgress) {
            realListState.animateScrollToItem((activeIndex - 2).coerceAtLeast(0))
        }
    }

    LazyColumn(
        state = realListState,
        modifier = (modifier as? Modifier ?: Modifier).fillMaxSize(),
        contentPadding = PaddingValues(top = 80.dp, bottom = 180.dp, start = 24.dp, end = 24.dp),
        verticalArrangement = Arrangement.spacedBy(16.dp),
    ) {
        itemsIndexed(lines) { index, line ->
            val isActive = index == activeIndex
            val alpha = if (isActive) 1f else 0.42f
            val content = when (line) {
                is SyncedLine -> line.content
                is KaraokeLine -> line.syllables.joinToString("") { it.content }
                else -> line.toString()
            }
            val translation = when (line) {
                is SyncedLine -> line.translation
                is KaraokeLine -> line.translation
                else -> null
            }

            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .combinedClickable(
                        onClick = { onLineClicked(line) },
                        onLongClick = { onLinePressed(line) },
                    )
                    .padding(vertical = 4.dp)
                    .graphicsLayer { this.alpha = alpha },
            ) {
                Text(
                    text = content,
                    style = realStyle.copy(
                        fontSize = if (isActive) (realStyle.fontSize.value + 4).sp else realStyle.fontSize,
                        fontWeight = if (isActive) FontWeight.Bold else FontWeight.Medium,
                    ),
                    color = realColor,
                )
                if (showTranslation && !translation.isNullOrBlank()) {
                    Spacer(Modifier.height(4.dp))
                    Text(
                        text = translation,
                        style = MaterialTheme.typography.bodyMedium,
                        color = realColor.copy(alpha = 0.75f),
                    )
                }
            }
        }
    }
}
