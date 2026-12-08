# Unigram desktop port

This package carries our Uno Platform/Skia desktop head for Unigram, based on
upstream Unigram 13.3.1 and the community Linux port as a reference. The source
tree is patched at build time; the desktop head lives under `port/Telegram.Linux`
and builds with Uno's `net10.0-desktop` target on Linux and macOS.

By default the wrapper reuses the Telegram API credentials from nixpkgs's
`telegram-desktop`. Override them at runtime with `UNIGRAM_API_ID` and
`UNIGRAM_API_HASH` from <https://my.telegram.org/apps>, or at build time via
`unigram.override { apiId = ...; apiHash = "..."; }`.

Linux uses the X11 host and D-Bus desktop services. macOS uses Uno's AppKit host
and skips Linux-only services. Native media and call helpers are optional and
degrade to stubs when their shared libraries are absent.

The port is derived from Lunigram's GPLv3 work and upstream Unigram. It is
maintained here as a source-buildable desktop variant, not as a prebuilt
Lunigram release.

The source stays on 13.3.1 until a newer upstream head has been rebased against
the desktop compatibility layer. The update script attempts a bump and rolls it
back unless the patched port builds.
