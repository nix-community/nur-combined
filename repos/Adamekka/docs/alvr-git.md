# ALVR

This package builds ALVR from upstream's `main` branch and adds back Linux direct mode. The headset needs a nightly client with the same development version, such as `21.0.0-dev17`.

When the version changes, ALVR clears its saved devices the next time the dashboard opens. Write down any manual IP addresses before upgrading. Afterwards, trust the headset again or turn the wired connection back on.

## SteamVR startup

After a SteamVR update or file verification, click **Launch SteamVR** in ALVR Dashboard. The dashboard restores missing library links before SteamVR starts. Launching SteamVR from Steam skips this check.

SteamVR's bundled Qt 5.5 can [crash `vrmonitor` during startup](https://github.com/ValveSoftware/SteamVR-for-Linux/issues/1062) when it loads OpenSSL 3. For affected installations, the dashboard links `libcrypto` and `libssl` in SteamVR's `bin/linux64/qt/lib` to the OpenSSL 1.0 libraries shipped with Valve's Legacy Steam Runtime. This leaves the system libraries unchanged.

Keep Legacy Steam Runtime in the same Steam library as SteamVR. If the dashboard reports missing libraries, install or verify the runtime there and launch SteamVR again. The repair preserves existing files and links.

## Linux direct mode

In November 2026, upstream replaced its `master` branch with `main`. It [reviewed its AI-assisted code and dropped some of it](https://github.com/alvr-org/ALVR/pull/3450), including Linux direct mode. That brought back the older compositor wrapper, which renames SteamVR's `vrcompositor`. [SteamVR 2.16 and later can fail with error 303](https://github.com/alvr-org/ALVR/pull/3348) when it is renamed.

`linux-direct-mode.patch` restores direct mode and its later fixes from `master`. The patch lists the pull requests it combines and corrects where they install the firewall script. It applies to the server only, so the headset uses upstream's client.

The package handles two parts outside the patch:

- It deletes the files that direct mode replaces. ALVR compiles every C++ file it finds, so they cannot stay.
- It compiles the changed shaders from source, because the patch cannot contain binary files.

These changes from `master` are not included:

- [Gaze from other apps over OSC](https://github.com/alvr-org/ALVR/pull/3402) conflicts with how `main` handles eye tracking.
- [#3344](https://github.com/alvr-org/ALVR/pull/3344), which changes how the web server shuts down, [caused issues](https://github.com/alvr-org/ALVR/issues/3440) according to upstream.
- The NVIDIA colour patches for FFmpeg from [#3423](https://github.com/alvr-org/ALVR/pull/3423) are untested here. The picture may look too dark with NVIDIA encoding.

When a patch no longer applies or the build fails, the daily update fails and the package stays on its last working version. Rebase the patch onto the new version to continue. Changes to the files that the package deletes don't stop the update, so check them for fixes that direct mode also needs. If upstream supports direct mode again, remove the patch.

## USB connections

The package bundles Android tools with a static wrapper that clears `LD_LIBRARY_PATH` before starting ADB. SteamVR supplies its own library paths, which can load libraries incompatible with ADB's dependencies.

Native USB setup selects this wrapper directly. Upstream's usual ADB lookup prefers the host's `PATH`, which can bypass the wrapper and leave ALVR disconnected even when ADB detects the headset from a terminal. Keep the native USB selection and wrapper isolation when updating the package.

The patch applies only to native USB setup. The ALVR launcher's handling of downloaded releases keeps upstream's ADB selection and download behavior.

## Wireless connections

The Devices tab has an **Enable wireless** toggle below **Wired Connection**. It is enabled by default and saved with the session settings.

Turning it off stops discovery and new Wi-Fi connection attempts, including attempts to saved manual IP addresses. USB connections remain available, saved devices are retained, and an existing wireless stream can continue until it ends. Turning it back on resumes wireless connections with the existing discovery preferences.

### Known gaps

- If wireless is turned off while ALVR is trying several manual IP addresses, it can still try the remaining ones. All attempts together take at most one second, so this is left as is.
- If the discovery service stops unexpectedly, ALVR doesn't restart it until wireless is turned off and on again. Upstream has the same limit and needs a full restart.
