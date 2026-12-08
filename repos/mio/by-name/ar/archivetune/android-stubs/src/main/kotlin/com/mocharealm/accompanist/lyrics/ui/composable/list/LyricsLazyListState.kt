package com.mocharealm.accompanist.lyrics.ui.composable.list

import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember

class LyricsLazyListState(val lazyListState: LazyListState = LazyListState()) {
    val firstVisibleItemIndex: Int get() = lazyListState.firstVisibleItemIndex
    val firstVisibleItemScrollOffset: Int get() = lazyListState.firstVisibleItemScrollOffset
    val isScrollInProgress: Boolean get() = lazyListState.isScrollInProgress
}

@Composable
fun rememberLyricsLazyListState(): LyricsLazyListState {
    val listState = rememberLazyListState()
    return remember(listState) { LyricsLazyListState(listState) }
}
