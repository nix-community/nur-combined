# Gemini Desktop for Linux

Unofficial Linux packaging of the [Gemini Desktop](https://gemini.google.com/)
app, built from the community port
[xxnuo/gemini-desktop-linux](https://github.com/xxnuo/gemini-desktop-linux). It
repacks the official Windows Gemini Desktop `app.asar` with the community Linux
integration layer, so it is not a web wrapper and uses the Gemini Desktop quota
separately from Antigravity.

## Usage

Enable unfree packages and install `gemini-desktop-linux`:

```nix
{
  nixpkgs.config.allowUnfree = true;
  environment.systemPackages = [ pkgs.nur.repos.so1ve.gemini-desktop-linux ];
}
```

Or run it directly:

```sh
NIXPKGS_ALLOW_UNFREE=1 nix run --impure github:so1ve/nur-packages#gemini-desktop-linux
```

The wrapper reads `$XDG_CONFIG_HOME/gemini-desktop-flags.conf` and uses
`$XDG_CONFIG_HOME/gemini-desktop/electron` as its default `--user-data-dir`.
Use `.override { ... }` to change `enableBubblewrap`, `extraArgs`, or
`extraRuntimePackages`.

## Patches

The package applies these patches on top of the pinned upstream release:

- `patches/nixos-support.patch`: [PR #10](https://github.com/xxnuo/gemini-desktop-linux/pull/10), NixOS bubblewrap paths and non-FHS autostart.
- `patches/proxy-fetch.patch`: [PR #4](https://github.com/xxnuo/gemini-desktop-linux/pull/4), Electron `net.fetch` for OAuth so the system proxy and CA store are honored.
- `patches/wayland-capture.patch`: [PR #9](https://github.com/xxnuo/gemini-desktop-linux/pull/9), Wayland portal/PipeWire screen sharing that reuses a stream instead of reopening the portal for every frame.
- `patches/nixos-capture.patch`: local fix to use `GEMINI_CAPTURE_PYTHON` instead of `/usr/bin/python3`.

Wayland screen sharing uses the packaged PyGObject, GStreamer, and PipeWire
runtime. The wrapper exports `GEMINI_CAPTURE_PYTHON`, `GI_TYPELIB_PATH`, and
`GST_PLUGIN_SCANNER`, `GST_PLUGIN_SCANNER_1_0`, and
`GST_PLUGIN_SYSTEM_PATH_1_0` so `pipewiresrc`, `videoconvertscale`, `pngenc`,
`fakesink`, and `videotestsrc` are available without system packages.

## Updating

```sh
nix run .#update -- --force gemini-desktop-linux
```

The updater pins the latest release tag, copies `Cargo.lock`, computes the Go
`vendorHash`, and parses the CRX3 URL and SHA-256 from the upstream `PKGBUILD`.
Review the pinned sources and rebuild after updating.
