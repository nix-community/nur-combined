package androidx.hilt.lifecycle.viewmodel.compose

import androidx.compose.runtime.Composable
import androidx.lifecycle.SavedStateHandle
import androidx.lifecycle.ViewModel

@Composable
inline fun <reified VM : ViewModel> hiltViewModel(): VM =
    androidx.hilt.navigation.compose.hiltViewModel()

fun _createViewModelInstance(clazz: Class<*>, savedStateHandle: SavedStateHandle? = null): Any? =
    androidx.hilt.navigation.compose._createViewModelInstance(clazz, savedStateHandle)
