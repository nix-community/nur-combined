package androidx.media3.exoplayer

import android.content.Context
import androidx.media3.common.Player

open class DefaultLoadControl {
    companion object { }
}

/*
 * Upstream builds renderers as DefaultRenderersFactory(context).setEnableDecoderFallback(true);
 * the earlier stub had no constructor or setters.
 */
open class DefaultRenderersFactory(
    val context: Any? = null,
) {
    open fun setEnableDecoderFallback(enableDecoderFallback: Boolean): DefaultRenderersFactory = this

    open fun setExtensionRendererMode(extensionRendererMode: Int): DefaultRenderersFactory = this

    open fun setEnableAudioTrackPlaybackParams(enable: Boolean): DefaultRenderersFactory = this

    open fun setEnableAudioFloatOutput(enable: Boolean): DefaultRenderersFactory = this

    companion object {
        const val EXTENSION_RENDERER_MODE_OFF = 0
        const val EXTENSION_RENDERER_MODE_PREFER = 1
        const val EXTENSION_RENDERER_MODE_ON = 2
    }
}

abstract class ExoPlayer : Player {
    class Builder(context: Context) {
        fun setMediaSourceFactory(factory: Any): Builder = this
        fun setRenderersFactory(factory: Any): Builder = this
        fun setLoadControl(control: Any): Builder = this
        fun setTrackSelector(selector: Any): Builder = this
        fun setHandleAudioBecomingNoisy(handle: Boolean): Builder = this
        fun setWakeMode(mode: Int): Builder = this
        fun setAudioAttributes(attrs: Any, handleAudioFocus: Boolean): Builder = this
        fun build(): ExoPlayer = TODO()
    }
}
