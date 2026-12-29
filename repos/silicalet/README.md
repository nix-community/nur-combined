# nur-packages-silicalet

Personal [NUR](https://github.com/nix-community/NUR) packages.

All package sources are pinned by version/tag or commit and hash, so evaluation remains
pure and reproducible.

Package expressions live under `pkgs/apps`, `pkgs/tools`, and `pkgs/lang`.
Those directories are only for organization: exported attribute names, update
commands, and NUR consumers stay flat.

Packages that cannot be cross-platform because upstream ships only Linux
artifacts or because they depend on Linux-specific facilities are listed under
[Platform limitations](#platform-limitations).

## Platform limitations

Most packages are built from source and follow their `meta.platforms`
declaration. Packages that are inherently tied to Linux, or to a single Linux
architecture, are listed here:

| Package(s) | Supported platforms | Limitation |
| --- | --- | --- |
| `anneal-bin`, `cargo-anneal` | `x86_64-linux` | Upstream publishes the Anneal toolchain only as an x86_64 Linux archive; `cargo-anneal` is packaged against that toolchain. |
| `cangjie`, `cangjie-bin` | `x86_64-linux` | The Cangjie SDK and runtime hardcode `linux_x86_64_cjnative` library paths and the x86_64 dynamic linker. |
| `folia-major-bin` | `x86_64-linux` | This package uses upstream's Linux x86_64 release; upstream does not publish a Linux ARM64 build, and the wallpaper helper requires Wayland. |
| `ghost-downloader-3` | `x86_64-linux` | This package wraps only the upstream Linux x86_64 AppImage; it is not cross-platform. |
| `netviz-bin` | `x86_64-linux` | The upstream release bundle contains only Linux x86_64 binaries. |
| `nodecode-bin` | `x86_64-linux` | Upstream's published release is Linux x86_64 only; there is no ARM64 Linux binary. |
| `oh-dsh-bin` | `x86_64-linux` | Upstream provides only an x86_64 Linux AppImage and the packaged runtime uses an FHS wrapper. |
| `pililocal-bin` | `x86_64-linux` | Upstream provides only an x86_64 Linux AppImage and the packaged runtime uses an FHS wrapper. |
| `winpodx-bin` | `x86_64-linux` | Upstream provides only an x86_64 Linux AppImage for integrating Windows applications into the Linux desktop. |
| `agent-wechat-bin` | `x86_64-linux`, `aarch64-linux` | Packages the upstream Linux desktop `.deb` releases and their bundled `wx` CLI. |
| `craft-suite-bin`, `artcraft-launcher-bin`, `cadcraft-bin`, `deckcraft-bin`, `designcraft-bin`, `effectcraft-bin`, `figcraft-bin`, `filmcraft-bin`, `gridcraft-bin`, `lightcraft-bin`, `pdfcraft-bin`, `photocraft-bin`, `soundcraft-bin`, `vectorcraft-bin`, `wordcraft-bin` | `x86_64-linux`, `aarch64-linux` | Only Linux releases are packaged; macOS and Windows are not supported. |
| `honk-bin` | `x86_64-linux`, `aarch64-linux` | Honk is a Linux eBPF transparent proxy requiring Linux 6.12+, cgroup v2, bpffs, and NFQUEUE; it cannot run on macOS or Windows. |
| `meatshell`, `meatshell-bin` | Linux (`meatshell`); `x86_64-linux`, `aarch64-linux` (`meatshell-bin`) | MeatShell is a Linux desktop SSH/terminal client using Wayland/X11/GTK libraries; upstream binaries cover only the two listed architectures. |
| `neomacs-bin` | `x86_64-linux`, `aarch64-linux` | Upstream publishes only Linux binaries for these architectures. |
| `nyaterm-bin` | `x86_64-linux`, `aarch64-linux` | Upstream publishes only Linux AppImages for these architectures; the source package is not exported. |
| `qrypt-bin` | `x86_64-linux`, `aarch64-linux` | Upstream publishes only Linux binaries; FUSE mounting also depends on Linux `/dev/fuse`. |
| `rea`, `rea-full` | `x86_64-linux`, `aarch64-linux` | REA relies on Linux process utilities and Linux Frida bindings; no macOS or Windows build is packaged. |
| `repkg-bin` | `x86_64-linux`, `aarch64-linux` | Upstream self-contained .NET releases are published only for these Linux architectures. |
| `seekey` | Linux | Seekey is a Wayland keyboard visualizer using libinput, udev, systemd, and Wayland; it cannot run on macOS or Windows. |
| `attic-cache-image` | Linux (OCI image) | This is a Linux container image built with `dockerTools.buildLayeredImage`. |

Source packages with `meta.platforms = lib.platforms.unix` (`amber-lsp`,
`dnspick`, `kuake-cli`, `libtorrent-client-test`, `neu-cli`, `quarkpan`) are limited to Unix-like
platforms (including Cygwin, not native Windows), but they are not restricted
to Linux or to a single architecture. Other source packages (`code996`, `ipgw`,
`quien`, `uipro-cli`, `zlib-cli`) declare `lib.platforms.all`.

## Agent WeChat

`agent-wechat-bin` installs [Agent WeChat](https://github.com/thisnick/agent-wechat),
an unofficial WeChat desktop client, and its `wx` CLI. To start the local hub
with **Use this device**, your desktop session needs an unlocked Secret Service
keyring (such as GNOME Keyring). The bundled FFmpeg and ffprobe are available
to the app and CLI without replacing the commands on your system.

```console
nix run .#agent-wechat-bin
nix shell .#agent-wechat-bin -c wx --help
nix run .#update -- agent-wechat-bin
nix run .#update -- --arch aarch64-linux agent-wechat-bin
```

Manage upgrades through Nix rather than the desktop app's updater.

## libtorrent client_test

`libtorrent-client-test` provides upstream's [client_test](https://libtorrent.org/client_test.html)
terminal client. It follows the `libtorrent-rasterbar` version in Nixpkgs and
starts its own session, independent of qBittorrent. Use an empty directory to
avoid loading previous DHT state (`.ses_state`) or torrents (`.resume/`).

```console
nix run .#libtorrent-client-test -- -h
nix shell .#libtorrent-client-test
cd "$(mktemp -d)"
client_test --listen_interfaces='[::]:16881' \
  --alert_mask=error,dht,dht_log,dht_operation,session_log -f events.log -O stats.log
```

Use `--dht_bootstrap_nodes='[IPv6-address]:port'` to select a bootstrap node.
Press `g` for DHT activity, `l` for events, `t` for the selected torrent's
trackers, and `q` to quit.

## REA

`rea` packages [REA](https://github.com/morluto/rea), a reverse engineering CLI
and MCP server. Nix supplies Node.js and Linux process utilities; no global npm
installation is needed.

```console
nix run .#rea -- --help
nix run .#rea -- setup --client codex --dry-run
nix run .#update -- rea
```

The package follows official `rea-agents-*` releases and is included in daily
updates. Each build checks the CLI version/help and an actual MCP stdio
initialization and tool listing. CI builds it on native x86_64 and ARM64 Linux.
Frida's matching native binding is included by default, pinned by version and
hash for both architectures. The updater follows REA's locked Frida version,
and the build checks local device access and process enumeration.
Ghidra, JADX, browsers, and other analysis providers
must be configured separately for the workflows that use them.

`rea-full` combines REA and the extra tools listed below into one installable
package. Installing it in a profile, `environment.systemPackages`, or
`home.packages` exposes both REA and the tools' commands on your terminal PATH:

```console
nix profile add .#rea-full
nix run .#rea-full -- --help
nix shell .#rea-full -c jadx --version
```

It includes the same dependency list and has the same provider configuration
and version limitations described below; it does not register MCP or configure
external providers automatically.

Extra analysis tools are exported as package lists. Add them to NixOS's
`environment.systemPackages` or Home Manager's `home.packages` to make their
commands available in your terminal as well as to REA:

```nix
let
  reaDependencies = inputs.nur-packages-silicalet.lib.reaDependencies pkgs;
in {
  environment.systemPackages = [
    inputs.nur-packages-silicalet.packages.${pkgs.stdenv.hostPlatform.system}.rea
  ] ++ reaDependencies.all;
  # Or select groups: reaDependencies.android ++ reaDependencies.packets
}
```

The groups are `native` (Ghidra), `android` (JADX, JDK, adb), `browser`
(Chromium), `packets` (Wireshark CLI and util-linux), `firmware` (binwalk,
unblob and util-linux), and `captures` (mitmproxy). `all` combines these lists
without duplicates. The function uses your supplied `pkgs`, so the tools follow
your configuration's nixpkgs. With a traditional NUR import, use
`nur.repos.silicalet.lib.reaDependencies.all` instead.

This is a convenience list, not a guarantee that every REA provider is ready.
In this repository's pinned nixpkgs, WABT is 1.0.41 rather than REA's required
1.0.42, and sigrok-cli does not match REA's required 0.7.2; both are excluded.
Commercial engines, specialized Python tools and format-specific firmware
extractors are not included. Providers still need their upstream configuration;
in particular, set the applicable `REA_*_PRLIMIT_COMMAND` to
`${pkgs.util-linux}/bin/prlimit` on NixOS instead of `/usr/bin/prlimit`.
Installing the lists does not set these environment variables or register MCP.

Manage upgrades through Nix rather than `rea update`. Updating this repository
does not upgrade your installed profile or Home Manager generation: update your
flake input and rebuild, or upgrade the profile containing REA.

For a declarative MCP configuration, set the command to `"${rea}/bin/rea"`
(where `rea` is this repository's package in your Nix configuration) and arguments
to `[ "mcp" ]`. Rebuilding then updates the command along with the package.
Alternatively, use the absolute path to `rea` in a persistent Nix profile.
Upstream `rea setup` records specific runtime and script paths; registrations
created that way must be refreshed after a Nix upgrade to avoid starting an old
store path. Use a persistent installation before applying setup; `nix run` alone
does not keep the package rooted against garbage collection.

## Nodecode

`nodecode-bin` packages the official Linux x86_64 release of
[Nodecode](https://github.com/nodecode-ai/nodecode), a coding agent running in
Common Lisp. The executable includes SBCL; no separate Lisp installation is
needed. Nix supplies OpenSSL, SQLite, Bash, Git and CA certificates, and keeps
the shipped source, cells and compiled cells beside the executable.

```console
nix run .#nodecode-bin -- --help
nix run .#nodecode-bin
nix profile add .#nodecode-bin
nix run .#update -- nodecode-bin
```

First launch opens upstream setup; configure your own model provider and
credentials. State stays in `~/.nodecode/` (or `NODECODE_HOME`). Upstream does
not publish an ARM64 Linux binary. The x86_64 package is included in CI and
daily tool updates; release versions, archive URLs and hashes are pinned.
The build checks CLI startup, Lisp evaluation, SQLite and OpenSSL hashing.

Manage installed versions through Nix, not `nodecode update`. The package does
not use upstream's `current`-link layout, so automatic self-updates default to
off; the upstream installer is not included. Keep `update.mode` set to `off`
if reusing an existing configuration that enabled it. Updating this checkout
does not upgrade your installed profile or NixOS/Home Manager generation.

If `nodecode` still reports an older version or a missing `nodecode-context`
dependency, check `type -a nodecode` and `readlink -f "$(command -v nodecode)"`.
An older source-built package can remain active until its Home Manager or NixOS
generation is rebuilt. Select `nodecode-bin` in that configuration, then update
its NUR input and rebuild. `nix run .#nodecode-bin` runs this package directly
without switching your installed generation.

Upstream may enable its background gateway automatically on first launch in
your account's home. Install persistently before using it. After a Nix upgrade,
run `nodecode gateway restart` from the new package: the generated user service
records the executable's store path. Alternatively, manage the gateway
declaratively with `ExecStart = "${nodecode-bin}/bin/nodecode serve"` in your
own service configuration.

Nodecode's agent code runs with your account's permissions; it is not sandboxed
by default. Optional cells, MCP servers and sandbox mode may require additional
programs on your PATH.

## NEU CLI

`neu-cli` builds [neu-cli](https://github.com/silicalet/neu-cli) from source and
installs the `neu` command for Northeastern University campus services:

```console
nix run .#neu-cli -- --help
nix run .#neu-cli -- webvpn ipgw.neu.edu.cn
```

The package runs the upstream Haskell tests during the build and includes
`xdg-open` for `webvpn --open`.
The build removes dependency upper bounds from `neu.cabal` while keeping the
minimum versions. It uses a package-local `http-types 0.12.6` to match upstream.
Commands that access campus services require the
appropriate network access and, where applicable, your own account.
Upstream has no release tags, so the package pins a commit and its updater
follows the default branch. It is included in the default update set;
update it with `nix run .#update -- neu-cli`.

## Quark Drive CLIs

Run either client:

```console
nix run .#quarkpan -- --help
nix run .#kuake-cli -- --help
```

`quarkpan` builds [quarkpan-rs](https://github.com/niuhuan/quarkpan-rs)
from a pinned commit; its updater follows the default branch because upstream
has no release tags. `kuake-cli` builds tagged releases of
[kuake_cli](https://github.com/zhangjingwei/kuake_cli) and installs the `kuake`
command. Both clients require your own Quark cookies for cloud operations.
Both packages are included in the default update set.

`kuake-cli` carries a path-guard patch that checks every symbolic-link hop.
This keeps system and credential paths protected even when `/etc` files point
into `/nix/store`, as in the CI container. All upstream Go tests remain enabled,
with additional symlink-chain regressions; the x86_64 package is also built by
the pull-request build workflow.

## Qrypt

`qrypt-bin` packages the official Linux x86_64 and ARM64 releases of
[qrypt](https://github.com/yinzhenyu-su/qrypt), a cloud drive CLI and FUSE
filesystem with optional rclone-compatible content and filename encryption.

```console
nix run .#qrypt-bin -- --help
nix run .#qrypt-bin -- fs list --config ./qrypt.toml /
nix run .#qrypt-bin -- mount --config ./qrypt.toml
```

Configure your own backends and credentials in `qrypt.toml` following the
upstream documentation. One-shot `fs` operations do not need a FUSE mount.
Mounting requires the host's `/dev/fuse` and a working FUSE setup. The package
provides `fusermount3` and prefers NixOS's privileged helpers in
`/run/wrappers/bin`. Upstream's explicit unmount helper uses conventional
`/bin` or `/usr/bin` paths; on NixOS, use `fusermount3 -u <mount-point>` if
automatic unmount fails.

The build checks an encrypted local-backend upload/download round trip.
Both architectures are included in CI and automatic updates. Update with
`nix run .#update -- qrypt-bin` (or add `--arch aarch64-linux`). Manage installed
versions through Nix rather than the upstream `upgrade`/`uninstall` commands.

## ArtCraft creative suite

`craft-suite-bin` installs all thirteen Craft applications and ArtCraft Launcher
from official Linux releases, including their headless CLIs, desktop entries,
icons, and licenses. Both `x86_64-linux` and `aarch64-linux` are supported.

```console
nix build .#craft-suite-bin
nix run .#photocraft-bin
nix shell .#photocraft-bin -c photocraft-cli --help
```

For a permanent installation, add `craft-suite-bin` to your NixOS or Home Manager
package list. Each application is also available separately: `photocraft-bin`,
`vectorcraft-bin`, `filmcraft-bin`, `lightcraft-bin`, `pdfcraft-bin`,
`effectcraft-bin`, `designcraft-bin`, `figcraft-bin`, `wordcraft-bin`,
`soundcraft-bin`, `deckcraft-bin`, `cadcraft-bin`, `gridcraft-bin`, and
`artcraft-launcher-bin`. The suite itself has no single default executable.

Manage these installations and updates through Nix. The launcher's own
installer and self-updater do not manage the read-only Nix store; applications
downloaded by the launcher are separate installations and may need additional
NixOS runtime support. The separate ArtCraft AI studio has no official Linux
binary and is not included. These applications are still early releases;
packaging does not imply that every editing feature is complete.

Update all Craft packages, or one application:

```console
nix run .#update -- craft-suite-bin
nix run .#update -- photocraft-bin
nix run .#update -- --arch aarch64-linux craft-suite-bin
```

The suite is included in the default daily update set. The updater pins each
application's version, download URL, and SHA-256 independently for each
architecture. CI builds the full suite on native x86_64 and ARM64 runners;
each application's build also checks its bundled CLI's `--help` command.

## Honk

`honk-bin` packages the official static musl release for `x86_64-linux` and
`aarch64-linux`. The source recipe remains in `pkgs/tools/honk/default.nix` but is
temporarily not exported through NUR or the flake.

The default `full` build includes Clash API, Native API and
both editions of Doona. Setting `withDoona = false` via `package.override`
selects the upstream `native-api` feature set: no embedded UI **and no Clash API**.

```nix
{ inputs, ... }:
{
  imports = [ inputs.nur-packages-silicalet.nixosModules.honk ];
  services.honk-proxy = {
    enable = true;
    configDir = "/etc/honk"; # entry: /etc/honk/config.dae
    # Alternatively, set only configFile = "/run/secrets/honk.dae";
    doona = true;
  };
}
```

Use exactly one absolute runtime path string. `configFile` may be a symlink;
Honk resolves `include { config.d/*.dae }` against the **resolved entry's parent**.
The module does not read credentials at evaluation time or copy them into the
store. The entry, include tree, symlinks and their parents must be controlled
by the administrator: `honk-core.service` reads them as root. The service
preloads the NFQUEUE kernel modules by default, matching the AUR package; set
`loadNfqueueModules = false` to skip the `modprobe`. If
`experimental.native_api.config_write` is enabled, point `configFile`/`configDir`
at a writable runtime location: `environment.etc` entries are store symlinks and
cannot be rewritten by the UI.

`doona` selects the package variant, not a listener. To serve the UI, explicitly
enable `experimental.native_api` in the Honk config with authentication, bind
to loopback and choose `ui: 'embedded'` or `'embedded-lite'`. The module does
not configure the firewall: the transparent listeners live in Honk's `daens`
namespace, so opening `tproxy_port` on the host has no effect. It links nixpkgs'
`v2ray-geoip` and `v2ray-domain-list-community` into `/var/share/honk`, the
fallback role `/usr/share/honk` has in the AUR package. Files in
`global.data_dir`, including Native API geodata updates, therefore take
precedence. Override `assets` or `assetsPath`, or set `assetsPath = null`, to
change or disable the links.

For a CLI-only installation, import `homeModules.honk` in Home Manager and set
`programs.honk.enable = true`. It does not start a user service. Real interception
requires Linux 6.12+, cgroup v2 and mounted bpffs; keep a recovery path for the
first start. Hot-reloadable config changes use `systemctl reload honk-core`;
native API or interface changes require a restart.

`honk-bin` full and native-api release hashes update together per architecture.

## RePKG

`repkg-bin` packages the official self-contained .NET releases of
[repkg-ng](https://github.com/addallno/repkg-ng), a Wallpaper Engine PKG/TEX
packer, extractor and converter for `x86_64-linux` and `aarch64-linux`.

```console
nix run .#repkg-bin -- --help
nix run .#repkg-bin -- info ./wallpaper.pkg
nix run .#repkg-bin -- extract ./wallpaper.pkg
nix run .#update -- repkg-bin
```

The self-contained .NET runtime stays beside `RePKG.dll`; Nix supplies ICU,
OpenSSL and zlib. Video texture repacking probes dimensions with `ffprobe` when
it is available on `PATH`; otherwise pass `--video-width` and
`--video-height`. The package is included in the default update set, and CI
builds both architectures. Update ARM64 pins with
`nix run .#update -- --arch aarch64-linux repkg-bin`.

## Anneal

Anneal is packaged in two parts:

- `anneal-bin` packages the official prebuilt x86_64 Linux toolchain archive.
  It contains only the toolchain archive and **does not include the
  `cargo-anneal` CLI**.
- `cargo-anneal` builds the CLI from the published crates.io release; it does
  not bundle the toolchain archive.

Use the CLI with the pinned toolchain archive:

```console
archive="$(nix build --no-link --print-out-paths .#anneal-bin)/share/anneal/anneal-toolchain-linux-x86_64.tar.zst"
nix run .#cargo-anneal -- setup --local-archive "$archive"
nix run .#cargo-anneal -- verify --request request.json
nix run .#update -- anneal-bin cargo-anneal
```

Installing `cargo-anneal` also makes `cargo anneal` available as a Cargo
subcommand. Without `--local-archive`, `cargo anneal setup` downloads the
upstream archive pinned in the crate; both packages follow the same
`anneal-v*` release.

Both packages are x86_64 Linux only. The archive binaries use
`/lib64/ld-linux-x86-64.so.2` and `$ORIGIN` RPATHs, so on NixOS they require a
standard glibc loader path (such as `programs.nix-ld` or an FHS environment).
Both packages are included in daily tools updates.

## Update packages

Update selected packages:

```console
nix run .#update -- amber-lsp quien
```

Update every package in the default update set:

```console
nix run .#update -- --all
```

Running without a package only shows the usage and available package names:

```console
nix run .#update
```

Show the default update set without changing anything:

```console
nix run .#update -- --list
```

Binary packages update `x86_64-linux` by default. Select the ARM64 release
assets explicitly when needed:

```console
nix run .#update -- --arch aarch64-linux nyaterm-bin meatshell-bin
```

The updater is [maintainers/update.py](./maintainers/update.py). It edits the
checkout in the current working directory; set `NUR_PACKAGES_ROOT` to point it
at a different checkout. Regular
packages go through `nix-update` with build validation and formatting. Binary
packages select the requested system's GitHub Release asset, version, and
hash. A failure in one package is reported and the remaining packages still
update; the command exits nonzero after the full set if any package failed.
The default update set uses `meatshell-bin` to avoid rebuilding its
slower source package. `nyaterm` is binary-only and updates through `nyaterm-bin`.
Both select the matching release asset for `x86_64-linux` or `aarch64-linux`;
MeatShell uses its official ARM64 tarball because upstream does not publish an ARM64 AppImage.
`nyaterm-bin` tracks the stable release, which is now the GPUI build.

`cangjie` is built from the upstream source repositories, while the previous
vendor binary package remains available as `cangjie-bin`.

## Automatic updates

Package updates run in independent category workflows, daily at 03:17 UTC
(11:17 Asia/Shanghai), or manually from the Actions page:

| Workflow | Category | ARM64 binary updates |
| --- | --- | --- |
| `update-apps.yml` | `pkgs/apps` | agent-wechat, craft-suite, meatshell, neomacs, nyaterm |
| `update-tools.yml` | `pkgs/tools` | honk-bin, qrypt, repkg-bin |
| `update-ctf.yml` | `pkgs/ctf` (REA) | Frida bindings for both architectures are handled by the REA updater |

These workflows call `update-packages.yml`, which is reusable rather than a
standalone scheduled workflow. Each category validates its native x86_64 builds
and configured ARM64 pins before committing only its own package directory.
A failed category publishes nothing but does not block the other categories;
in particular, a REA failure cannot prevent apps/tools updates. Failures within
the same category still block that category's commit.

Only the tools workflow updates and commits `flake.lock`. Categories have
separate concurrency groups. Concurrent pushes fetch and rebase onto the default
branch, retrying a rejected push up to five attempts; merge conflicts stop the
job instead of overwriting changes. `rea` and `rea-full` keep their public Nix
attribute names, with definitions under `pkgs/ctf/rea`.
`lang/cangjie` remains manually maintained, as it was not in the automatic update set.

Projects with maintained binary packages use `meatshell-bin`, `neomacs-bin`,
and `nyaterm-bin`. MeatShell's source package is excluded from automatic updates;
NyaTerm is exported only as `nyaterm-bin`. The workflows use the repository-provided
`GITHUB_TOKEN` and therefore requires GitHub Actions to have read/write
workflow permissions and permission to push to the default branch.
After pushing an update, it explicitly dispatches the regular package build
workflow because commits made with `GITHUB_TOKEN` do not trigger another
workflow from the ordinary `push` event.

## Folia

`folia-major-bin` packages the official Linux x86_64 release, including Electron,
FFmpeg, and the Wayland wallpaper helper. Upstream does not publish Linux ARM64
binaries. Run it with `nix run .#folia-major-bin`; update its pinned release with
`nix run .#update -- folia-major-bin`. It is included in the default update set.

Wallpaper mode requires a compositor supporting `wlr-layer-shell`. If graphics
render incorrectly, try `FOLIA_LINUX_GRAPHICS_MODE=swiftshader` or `software`.
Optional analysis models are downloaded by Folia into its user data directory.

## PiliLocal

`pililocal-bin` wraps the official Linux x86_64 AppImage of
[PiliLocal](https://github.com/Lantichr/PiliLocal), a local-mode fork of
PiliPlus. Favorites, follows, history, watch-later and playback progress are
stored locally when not signed in. The package supplies GTK, WebKitGTK, libmpv
and GStreamer in an FHS environment; its desktop entry keeps the
`x-scheme-handler/bilibili` MIME type. Upstream publishes no Linux ARM64 build.

The desktop entry is installed as `PiliLocal` with its own `pililocal.png` icon
so it does not collide with the PiliPlus icon in the profile. Upstream still
shares PiliPlus's D-Bus identity (`com.example.piliplus`) and its storage/temp
locks (for example `/tmp/PiliPlus`); quit PiliPlus before launching PiliLocal,
otherwise activation may be forwarded to PiliPlus or cache opening may fail.

```console
nix run .#pililocal-bin
nix run .#update -- pililocal-bin
```

The package is included in the default update set. Its updater follows the
`2.x-local` GitHub releases and pins the AppImage URL, including the build
number in the asset file name.
