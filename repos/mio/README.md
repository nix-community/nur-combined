# nurpkgs

run a program: `nix run github:mio-19/nurpkgs#android-translation-layer_patched`

every `<name>_patched` package is also exposed under the `patched` attribute set, so `patched.android-translation-layer` and `android-translation-layer_patched` are the same derivation

see all packages: <https://nur.nix-community.org/repos/mio/> How to use (NUR guide) <https://nur.nix-community.org/documentation/> You will want to use `nur.repos.mio.*`

See cachix pins for betterbird linux builds by shelvacu https://app.cachix.org/cache/mio#pins

Too tired to write the build scripts. Free (free as in free beer) LLMs are used and build scripts are generally sloppy here, except for: betterbird

Some packages are fully broken or mostly broken. Some packages are deprecated without a clear marking. Packages do not have correct `meta.license` and `meta.sourceProvenance`. Packages could break your system or cause other damages. I am not putting efforts to maintain this package collections to a quality that is ready to support users, except for: betterbird

THERE IS NO WARRANTY FOR THE PROGRAM, TO THE EXTENT PERMITTED BY APPLICABLE LAW. EXCEPT WHEN OTHERWISE STATED IN WRITING THE COPYRIGHT HOLDERS AND/OR OTHER PARTIES PROVIDE THE PROGRAM “AS IS” WITHOUT WARRANTY OF ANY KIND, EITHER EXPRESSED OR IMPLIED, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE. THE ENTIRE RISK AS TO THE QUALITY AND PERFORMANCE OF THE PROGRAM IS WITH YOU. SHOULD THE PROGRAM PROVE DEFECTIVE, YOU ASSUME THE COST OF ALL NECESSARY SERVICING, REPAIR, CORRECTION, OR OTHER COSTS.

IN NO EVENT UNLESS REQUIRED BY APPLICABLE LAW OR AGREED TO IN WRITING WILL ANY COPYRIGHT HOLDER, OR ANY OTHER PARTY WHO MODIFIES AND/OR CONVEYS THE PROGRAM, BE LIABLE TO YOU FOR DAMAGES, INCLUDING ANY GENERAL, SPECIAL, INCIDENTAL OR CONSEQUENTIAL DAMAGES ARISING OUT OF THE USE OR INABILITY TO USE THE PROGRAM (INCLUDING BUT NOT LIMITED TO LOSS OF DATA OR DATA BEING RENDERED INACCURATE OR LOSSES SUSTAINED BY YOU OR THIRD PARTIES OR A FAILURE OF THE PROGRAM TO OPERATE WITH ANY OTHER PROGRAMS), EVEN IF SUCH HOLDER OR OTHER PARTY HAS BEEN ADVISED OF THE POSSIBILITY OF SUCH DAMAGES.

+ linux: x86_64-v3, aarch64
+ darwin: aarch64

To use modules: (Note that system isn't defined by default in some contexts. You could define it or replace it with a constant like `x86_64-linux`)

```nix
  imports = [
    inputs.nur.legacyPackages."${system}".repos.mio.modules.zfs-impermanence-on-shutdown
  ];
```

Toshy: NixOS module `nixosModules.toshy` (udev, uinput, `input` group — required for the keymapper unless you already provide those) plus Home Manager module `homeModules.toshy` (runtime + user files + systemd user services).

```nix
# NixOS
imports = [ inputs.mio.nixosModules.toshy ];
# or inputs.mio.legacyPackages.${system}.modules.toshy
services.toshy = { enable = true; users = [ "yourname" ]; };

# Home Manager
imports = [ inputs.mio.homeModules.toshy ];
# or inputs.mio.legacyPackages.${system}.homeModules.toshy
services.toshy.enable = true;
# Optional: keep Command on physical Meta (also on PC keyboards).
services.toshy.keyboardType = "Apple";
# On desktops that do not use KWin: services.toshy.installKwinScript = false;
```

Use without nur: add to flake.nix inputs

```

    mio = {
      url = "git+https://github.com/mio-19/nurpkgs.git";
      inputs.nixpkgs.follows = "nixpkgs";
    };
```

Some packages are only available without nur as they failed to evaluate under nur constraints (no IFD): while update works, document needs on-nur-search <https://github.com/nix-community/NUR/issues/1020#issuecomment-5134383935>

+ gifcurry
+ prospect-mail
+ line
+ notepad-plus-plus
+ adobe-acrobat-reader
+ insta360-studio
+ rclone-browser (qt6)
+ supertuxkart-evolution

```
inputs.mio.packages.${pkgs.stdenv.hostPlatform.system}.downkyicore
pkgs.nur.repos.mio.downkyicore

inputs.mio.legacyPackages."${system}".modules.howdy
inputs.nur.legacyPackages."${system}".repos.mio.modules.howdy
```

## cache

binary cache is provided as best effort. binary cache is frequently *NOT* up to date and you will frequently have to build packages from source code because github actions is often not sufficient to compile packages. Solutions to provide up to date binary cache do require money every month

```nix
  nix = {
    settings = {
      substituters = [
        "https://mio.cachix.org/"
      ];
      trusted-public-keys = [
        "mio.cachix.org-1:FlupyyLPURqwdRqtPT/LBWKsXY7JKsDkzZQo2K6LeMM="
      ];
    };
  };
```

```zsh
--option 'extra-substituters' 'https://mio.cachix.org/' --option extra-trusted-public-keys "mio.cachix.org-1:FlupyyLPURqwdRqtPT/LBWKsXY7JKsDkzZQo2K6LeMM="
```

## sources - where files were copied from / Vendored Packages

files are copied from following locations. some are modified in this repo and some are not.

+ minetest591 - from nixos-24.11 commit 50ab793786d9de88ee30ec4e4c24fb4236fc2674 <https://github.com/NixOS/nixpkgs/blob/nixos-24.11/pkgs/games/minetest/default.nix>
+ minetest580 & irrlichtmt - parent of <https://github.com/NixOS/nixpkgs/commit/d61c03fe460f6349e5173e007fb2b678c33bed36> commit 33c8b1a7202d4c22d74f4db73666e9a868069d2c
+ wireguird <https://discourse.nixos.org/t/go-version-error-requires-go1-17-or-later/69176/4>
+ shared folder, zfs-impermanence-on-shutdown.nix <https://github.com/chaotic-cx/nyx/commit/39b1da91e4344890e38f406f64e3e0d5731c5e5f>
+ betterbird package — <https://github.com/NixOS/nixpkgs/pull/528210> (PR commit 64438b57119d6895698b2bbf5f7d0479c3f26de8); version/source hashes updated locally since then
+ brave-origin (`by-name/br/brave-origin/`) — repackaged as reproducible source materialization using nixpkgs `gclient2nix` conventions (`source-lock.json` + `gclient-deps.json`) with updater workflow in `update.sh`
+ buildMozillaMach (`by-name/bu/buildMozillaMach/`) — synced with nixpkgs commit [`bee34696c780fc81f0558eb69d3ddb86b5c4a421`](https://github.com/NixOS/nixpkgs/tree/bee34696c780fc81f0558eb69d3ddb86b5c4a421/pkgs/build-support/build-mozilla-mach); local changes against nixpkgs recorded in [`nixpkgs.patch`](by-name/bu/buildMozillaMach/nixpkgs.patch)
+ wrapFirefox (`by-name/wr/wrapFirefox/`) — synced with nixpkgs commit [`bee34696c780fc81f0558eb69d3ddb86b5c4a421`](https://github.com/NixOS/nixpkgs/tree/bee34696c780fc81f0558eb69d3ddb86b5c4a421/pkgs/applications/networking/browsers/firefox/wrapper.nix); local changes against nixpkgs recorded in [`nixpkgs.patch`](by-name/wr/wrapFirefox/nixpkgs.patch)
+ wrapThunderbird (`by-name/wr/wrapThunderbird/`) — synced with nixpkgs commit [`bee34696c780fc81f0558eb69d3ddb86b5c4a421`](https://github.com/NixOS/nixpkgs/tree/bee34696c780fc81f0558eb69d3ddb86b5c4a421/pkgs/applications/networking/mailreaders/thunderbird/wrapper.nix); local changes against nixpkgs recorded in [`nixpkgs.patch`](by-name/wr/wrapThunderbird/nixpkgs.patch)
+ beammp-launcher nixpkgs commit 68990df0529b74cde8b63cd1d5f5f5550e630a0c
+ cacert_3108 <https://github.com/NixOS/nixpkgs/blob/9a9ab6b9242c4526f04abeeef99b8de1d7af1fea/pkgs/data/misc/cacert/default.nix>
+ <https://github.com/emmanuelrosa/erosanix/tree/master/pkgs/mkwindowsapp> commit 464f070d952afff764d82041d371cfee3e689d2a mkwindowsapp mkwindowsapp-tools line.nix hooks lib pkgs/wineshell
+ android-translation-layer (`by-name/an/android-translation-layer/`) — nixpkgs commit 104240a772428cc2e20d8fd86c9ddbb886bbaff2 (then updated to latest upstream)
+ bionic-translation (`by-name/bi/bionic-translation/`) — nixpkgs commit 104240a772428cc2e20d8fd86c9ddbb886bbaff2 (then updated to latest upstream)
+ art-standalone (`by-name/ar/art-standalone/`) — nixpkgs commit 104240a772428cc2e20d8fd86c9ddbb886bbaff2 (then updated to latest upstream)
+ local-ai nixpkgs commit 7377f649a8671844d42dde9ea739961f06ce7edf
+ <https://github.com/maydayv7/dotfiles/raw/refs/heads/stable/packages/wine/notepad++.nix>
+ rclone-ui nixpkgs commit df70bd515ec9175798339adf2ae6a22052d86577
+ pkgs/games/stuntrally/ nixpkgs commit 249e5cbb33fb2ba40ba49cf4ef4bd4c240503516
+ a9ac63c96516b5c14658a14a04fdb1248529d01b nix-output-monitor
+ polkit nixpkgs 88d3861acdd3d2f0e361767018218e51810df8a1
+ darling nixpkgs commit 01b6610eb0c98ee6d840e0d060cb41e334879f65^ 31bdcff5843e30d33eb758334435298a571bd2af^ <https://github.com/NixOS/nixpkgs/commit/31bdcff5843e30d33eb758334435298a571bd2af>
+ widevine-firefox <https://github.com/ToborWinner/teanyth/blob/263decae003ec1b7ed0f7cde30b57c6f2f320c0e/pkgs/firefox-widevine.nix#L4>
+ fdroidcl_git - copied from nixpkgs and updated to <https://github.com/Hoverth/fdroidcl/commit/d870160f16a22836d13f59acdabcd70709c68db6>


+ versionCheckHomeHook <https://github.com/numtide/llm-agents.nix/tree/main/packages/versionCheckHomeHook> commit 04df876de28f0684a0d7110444d7f64da5c14d17
+ bifrost_patched (`by-name/bi/bifrost_patched/`) — nixpkgs' `bifrost` (the maximhq LLM gateway, not this repo's zacharee Bifrost firmware downloader) with Darwin added to `meta.platforms`.
+ ryubing_patched (`by-name/ry/ryubing_patched/`) — nixpkgs' `ryubing` with the Darwin packaging added: installs the desktop file and icon so `desktopToDarwinBundle` can generate a macOS application bundle.
+ famistudio_patched (`by-name/fa/famistudio_patched/`) — nixpkgs' `famistudio` with the Darwin packaging added: installs a desktop entry and the upstream scalable icon so `desktopToDarwinBundle` can generate `FamiStudio.app`.
+ xpipe_patched (`by-name/xp/xpipe_patched/`) — nixpkgs' `xpipe` with the upstream macOS portable app bundle packaged for Darwin.
+ disktree_patched (`by-name/di/disktree_patched/`) — nixpkgs' `disktree` with ZFS-hostile checkFlags skipped: `disk_usage_is_whole_allocation_units` (`st_blocks` lags until txg commit; same as [nixpkgs#599553](https://github.com/NixOS/nixpkgs/pull/599553)), plus three tests that create `0xff` filenames rejected when `utf8only=on`.
+ celeste64 (`by-name/ce/celeste64/`) — copied from nixpkgs commit [ac6b2166e7a9375683b8e98f860f273222337b16](https://github.com/NixOS/nixpkgs/tree/ac6b2166e7a9375683b8e98f860f273222337b16/pkgs/by-name/ce/celeste64) (`nixpkgs-unstable` lock); Darwin: `desktopToDarwinBundle`, Linux-only `runtimeDeps`, platforms include `*-darwin`
+ telegram-desktop_682 nixpkgs 8dc49b8b206a683d1f6605e0fd993c0f5d49c98d
+ jetbrains_idea-oss — IntelliJ IDEA Community built from JetBrains `idea/2026.3.2`
+ qq_bwrap - adapted from linuxqq-nt-bwrap https://aur.archlinux.org/packages/linuxqq-nt-bwrap
+ wechat_bwrap - adapted from AUR package wechat-universal-bwrap (https://aur.archlinux.org/packages/wechat-universal-bwrap) by 7Ji, leaeasy, and devome
+ gcenx-wine-staging / gcenx-wine-devel / gcenx-wine-stable — packaging adapted from [nobbmaestro/wine-stable-nix](https://github.com/nobbmaestro/wine-stable-nix); prebuilt Wine.app binaries from [Gcenx/macOS_Wine_builds](https://github.com/Gcenx/macOS_Wine_builds). Prefixed `gcenx-` to distinguish from nixpkgs `wine*` (Linux source builds; Darwin unsupported on nixpkgs-unstable).

* `wolfssl`: Copied from Nixpkgs commit `3040774c2f99756cc03c28dd78bbcb2bbd4e73f9` (the revision immediately before it was dropped from the tree), to support JNI for `art-standalone_patched`.
* `python27`: Copied from Nixpkgs commit `55280fa56481cd71b53545171eb9ec5ab44c3795` (the revision immediately before cpython 2.7 and its helpers were moved to resholve and subsequently removed from the top-level). It was removed in commit `e6871d9800efed3395535a879e323b546d96feab` (PR #516241). Details: `by-name/py/python27/README.md`.
* `pianotrans`: Copied from Nixpkgs commit `f1e9650b64f293a7accfc69508c1e649b7e6a43a` (the revision immediately before it was dropped in `83e6090d1801915f1845f6faa994e5f00a3f9f00`).
* `piano-transcription-inference`: Copied from Nixpkgs commit `83e6090d1801915f1845f6faa994e5f00a3f9f00` (the revision immediately before it was dropped in `bf55b4a6ed1577b567c8b6fb5c8a2eda8c31b869`).
* `electron_36-bin`: Copied from Nixpkgs commit [`4fb0462eccd53802e61d6b0dc70e7d98cc06d167`](https://github.com/NixOS/nixpkgs/tree/4fb0462eccd53802e61d6b0dc70e7d98cc06d167/pkgs/development/tools/electron/binary) (the revision immediately before it was removed by ["electron_36-bin, electron-chromedriver_36: remove"](https://github.com/NixOS/nixpkgs/commit/a5e221693999) on 2026-01-29, aliased to `throw` in nixpkgs on 2026-02-02). Preserved because `easyeda-pro` ships Electron 36.9.5 and its bundled `node_modules` native add-ons are compiled against Electron 36's Node ABI. Marked `knownVulnerabilities` (EOL); allow with `NIXPKGS_ALLOW_INSECURE=1` or `nixpkgs.config.permittedInsecurePackages`.
* `spidermonkey_128` (`by-name/ze/zeroad-unwrapped/spidermonkey-128/`): Copied from Nixpkgs commit `f6bf1059f02576e0b913c7b49d5e4eb6dda9cc22` (the previous flake pin, the last revision that still shipped it). 0 A.D. 0.28 only supports mozjs 128, which nixpkgs has since dropped.
* `zeroad`, `zeroad-data`, `zeroad-unwrapped` (`by-name/ze/`): Copied from Nixpkgs commit `f6bf1059f02576e0b913c7b49d5e4eb6dda9cc22` (the previous flake pin, the last revision that still shipped them); Nixpkgs removed them in `b1d7086fb773ea89ab8b6d0cd05678ac3153b671` (2026-11-08) over the end-of-life mozjs 128. `zeroad-unwrapped/package.nix` differs from that copy only by using the vendored `spidermonkey_128` above and by building 0 A.D. against `icu75` (the ICU nixpkgs builds that mozjs against): 0 A.D. pins no ICU itself and takes whatever `pkg-config icu-i18n/icu-uc` offers, which would mix it with the engine's ICU.
* `zeroad_patched` (`by-name/ze/zeroad_patched/`): 0 A.D. 0.28.0 built against nixpkgs' `spidermonkey_140`; `spidermonkey-140.patch` is upstream [PR #9350](https://gitea.wildfiregames.com/0ad/0ad/pulls/9350) ("Update SpiderMonkey to ESR 140.1", 10 commits by Itms and Ralph Sennhauser) adapted to the 0.28.0 release: only the file renames between 0.28.0 and the PR's base are translated (`Engine.h` → `ScriptEngine.h`, `Interface.cpp` → `ScriptInterface.cpp`, `Context.cpp` → `ScriptContext.cpp`, `Conversions.cpp` → `ScriptConversions.cpp`, `Exceptions.*` → `ScriptExceptions.*`), and its vendored-mozjs/CI hunks are dropped because Nixpkgs supplies system mozjs. 0 A.D. is built against `icu77` (the ICU nixpkgs' `spidermonkey_140` links, the one Firefox ESR 140 ships) instead of the default `icu` 78, avoiding the `libicuuc.so.77`/`.78` link conflict without rebuilding mozjs; the Atlas editor's wxWidgets stack (`gspell`, `webkitgtk`) still pulls ICU 78 into the closure.

## llm policy

headache. use LLM for boring no brain task

## Updating packages

Packages with an executable `passthru.updateScript` can be updated from the
repository checkout with:

```sh
nix run .#package-name.passthru.updateScript
```

For example:

```sh
nix run .#chatbox.passthru.updateScript
```

The daily GitHub Actions workflow discovers and runs all executable package
update scripts, then commits and pushes any resulting changes. Update scripts
implemented as Nix update-script combinator lists are transparently wrapped and executed as well.


## More


Cutefish (https://cutefish.org/) is a Wayland desktop. Enable the NixOS module; it registers the session, the lock-screen PAM service and the portals, and installs the shell plus the default applications. Installing one `pkgs.cutefish-*` package on its own does none of that. Pick **Cutefish (Wayland)** in an existing display manager, or enable the packaged Cutefish display manager.

```nix
imports = [ inputs.mio.nixosModules.cutefish ];
# or inputs.mio.legacyPackages.${system}.modules.cutefish

services.desktopManager.cutefish.enable = true;
services.displayManager.sddm.enable = true; # or gdm / lightdm, or:
# services.displayManager.cutefish-dm.enable = true;
services.displayManager.sddm.wayland.enable = true;

# Automatic login uses the shared display manager options:
services.displayManager.autoLogin.enable = true;
services.displayManager.autoLogin.user = "alice";

# Optional applications (preview, terminal, text editor, video player, calendar,
# system monitor, calculator, Clock, Disk Utility, Reef) can be dropped individually:
environment.cutefish.excludePackages = [ pkgs.cutefish-video-player ];
```

Reef is installed by default on x86_64 and aarch64 from Cutefish's Debian binaries.
Add `pkgs.cutefish-reef` to `environment.cutefish.excludePackages` to omit it.

The desktop has four VM tests, all on a virtio GPU in QEMU with a screenshot:

- `nix build .#checks.x86_64-linux.cutefish` follows the NixOS desktop-manager tests. SDDM logs a user into the Wayland session, and the test checks the registered session file, the compositor, session and shell processes, the logind session type, the session environment, the portal backend, `environment.cutefish.excludePackages`, and that nothing coredumped.
- `nix build .#checks.x86_64-linux.cutefish-dm` does the same with `services.displayManager.cutefish-dm.enable` and automatic login, and also checks that the daemon owns `display-manager.service` and its PAM service.
- `nix build .#checks.x86_64-linux.cutefish-dm-greeter` boots cutefish-dm without automatic login and checks the login-screen compositor, the greeter user, the greeter PAM service, and the logind greeter session.
- `nix build .#checks.x86_64-linux.cutefish-dm-splash` enables `boot.plymouth` on top of that: the login screen has to take the display over from the boot splash, which keeps DRM master until cutefish-dm quits it.

They boot QEMU VMs and are registered for x86_64-linux only.

Languages besides the ones in `i18n.supportedLocales` are not generated into the NixOS locale archive.
