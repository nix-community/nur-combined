# AGENTS.md - Zerozawa's NUR Repository

This repository is a **Nix User Repository (NUR)** with package definitions, a small library surface, CI filtering logic, and local `.agents` command/skill metadata.

## Source of Truth

When updating code or documentation, treat these files as authoritative:

- `default.nix` - exported packages plus reserved attrs `lib`, `modules`, `overlays`
- `lib/default.nix` - exported library helpers (currently `fetchPixiv`)
- `ci.nix` - CI build/cache selection rules; imported by `flake.nix`, not part of the NUR exports
- `flake.nix` - flake outputs (`legacyPackages`, filtered `packages`, `ciPackages`, `ciJobs`)
- `modules/default.nix` - current modules namespace (placeholder)
- `overlays/default.nix` - current overlays namespace (placeholder)
- `.agents/command/*.md` - repo-local omp command docs
- `.agents/skill/nix-packaging/SKILL.md` - repo-local omp nix-packaging skill
- `.opencode/opencode.jsonc` - OpenCode config and remote `context7` MCP setup
- `pkgs/*/AGENTS.md` - package-level packaging guides (currently `pkgs/banguminet/AGENTS.md`, `pkgs/pctx/AGENTS.md`)

## Current Repository Shape

```text
nur/
├── default.nix              # main export surface
├── flake.nix                # flake outputs and cache config
├── ci.nix                   # CI selection rules imported by flake.nix
├── pkgs/                    # 29 exported package definitions
├── lib/                     # library helpers (currently fetchPixiv)
├── modules/                 # placeholder NixOS modules namespace
├── overlays/                # placeholder overlays namespace
└── .agents/                # local omp command/skill metadata
```

## Current Exports

### Reserved attrs

- `lib`
- `modules`
- `overlays`

### Library helpers

- `fetchPixiv` - configurable Pixiv fetch helper with mirror and extension fallback

### Modules and overlays

- `modules/default.nix` currently exports `{ }`
- `overlays/default.nix` currently exports `{ }`

Do not document modules or overlays as active features unless they have been implemented.

## Package Inventory Summary

The repo currently exports 29 packages from `default.nix`, grouped roughly as:

- SR Vulkan ecosystem: `sr-vulkan` and four model packages
- Desktop readers and clients: `JMComic-qt`, `picacg-qt`, `LoveIwara`
- Media and streaming tools: `StartLive`, `bilibili_live_tui`, `lightnovel-crawler`, `mihomo-smart`
- MCP and developer tools: `agentic-contract`, `context-mode`, `jadx-headless-mcp`, `mcp-cli`, `pctx`, `pkl-vscode`, `rea-agents`, `truenas-mcp`, `wakaru`, `wechat-web-devtools-linux`
- Themes and utilities: `grub-theme-yorha`, `sddm-eucalyptus-drop`, `waybar-vd`, `zsh-url-highlighter`, `mikusays`, `fortune-mod-*`

Always derive exact package names from `default.nix`, not from README snippets or memory files.

## Common Build Patterns Actually Used Here

This repo is not limited to one packaging style. Examples worth following:

- `python3Packages.buildPythonApplication` / `buildPythonPackage`
  - Examples: `pkgs/JMComic-qt.nix`, `pkgs/picacg-qt.nix`, `pkgs/sr-vulkan.nix`
- `flutter347.buildFlutterApplication`
  - Example: `pkgs/LoveIwara/default.nix` — JSON pub lock, native source builders, desktop entry, and runtime FFI wrapping
- `buildGoModule`
  - Example: `pkgs/mihomo-smart.nix`
- `buildDotnetModule`
  - Example: `pkgs/banguminet/default.nix` — read `pkgs/banguminet/AGENTS.md` for deps.json regeneration
- `rustPlatform.buildRustPackage`
  - Examples: `pkgs/pctx/default.nix` — read `pkgs/pctx/AGENTS.md` before updating its fixed V8 and Swagger UI inputs — and `pkgs/wakaru.nix`
- `stdenv.mkDerivation` + `gradle.fetchDeps`
  - Example: `pkgs/jadx-headless-mcp/` — Gradle 9.9.4 (`gradle_9`) dependency lockfile in `deps.json`, regenerated via `mitmCache.updateScript`; `jar.nix` exposes the fat jar as `passthru.jar`. REA compiles `bridge/android/ReaJadxBridge.java` against the JAR and rejects any engine whose `rea_jvm_status.engine_reported_version` differs from its `JADX_RELEASE.version` constant, so `pkgs/rea-agents/default.nix` re-pins that constant (version, upstream tag commit, and the digest of the source-built JAR) in `postPatch`; bump `jadxRevision` there whenever jadx moves (see `pkgs/jadx-headless-mcp/AGENTS.md`)

## Repo-Specific Packaging Notes

### Export wiring

- Add new packages to `default.nix` with `pkgs.callPackage`.
- Add new library helpers to `lib/default.nix`.
- Reserved attrs `lib`, `modules`, and `overlays` are not normal package targets.

### CI behavior (`ci.nix` + `flake.nix` + `.github/workflows/build.yml`)

`ci.nix` excludes reserved attrs and flattens derivations recursively when `recurseForDerivations = true`; `flake.nix` imports it for `ciPackages` / `ciJobs`.

Filtering behavior:

- `meta.available = false` (broken, unsupported platform, or `knownVulnerabilities`) -> excluded from CI builds; reading `meta` never forces `drvPath`, so an unavailable package cannot abort evaluation
- unfree licenses -> excluded from build/cache sets
- `preferLocalBuild = true` -> buildable locally but excluded from cache set

The GitHub Actions workflow builds `.#ciJobs.x86_64-linux` with plain `nix build`
against the nixpkgs pinned in `flake.lock` (not a channel matrix), so cached
paths match what flake users build locally. Results are pushed with
`cachix watch-exec` in post-build-hook mode, which uploads only the paths built
during the run (substituted `dependencies` are not re-uploaded). Cache
substituters and trusted keys are declared once, in `flake.nix`'s `nixConfig`;
CI sets `accept-flake-config = true` in the runner's `nix.conf` so every nix
command in the job honours that block (a flake's `nixConfig` is otherwise
ignored with an "untrusted flake configuration setting" warning, even for
trusted users, unless it was accepted once and cached in
`$XDG_DATA_HOME/nix/trusted-settings.json`).
Scheduled and manually dispatched runs run `nix flake update` first and push the
bumped `flake.lock` only after the build against it succeeds.

### Flake behavior (`flake.nix`)

- `legacyPackages.<system>` imports `default.nix`
- `packages.<system>` filters derivations by platform compatibility
- `ciPackages.<system>` is the flattened list of buildable, cacheable exports; `ciJobs.<system>` is the same set keyed by derivation name, and CI enumerates those names as `nix build` installables
- `nixpkgs` tracks the `nixpkgs-unstable` channel; master pins are avoided because heavy runtime deps (chromium, flutter, calibre) are only Hydra-built for channel commits, so CI would compile them from source
- the flake config also publishes Cachix substituters and trusted keys

### Current implementation quirks worth remembering

- `JMComic-qt` and `picacg-qt` rely on `sr-vulkan-with-models`, not plain `sr-vulkan`
- The full SR Vulkan stack (`sr-vulkan`, models, `JMComic-qt`, and `picacg-qt`) is pinned to Python 3.13 because the upstream `abi3` wheel segfaults in `initSet` under Python 3.14 (observed with 2.0.1.1; 2.1.0 onward is not re-tested). Keep `sr-vulkan` at 2.2.1: 3.x switched to the new model layout from `moecodelab/sr-ncnn-vulkan-models` (`waifu2x/models-cunet/noise3_scale2.0x_model` etc.), while the PyPI `sr-vulkan-model-*` packages (1.0.1) and both Qt apps still use the legacy `../sr_vulkan_model_*/models/WAIFU2X_*.param` layout, so 3.2.0 fails every conversion with `model param file not found` (and additionally links `libomp.so.5`). Since 2.1.0 the x86_64 wheel is `manylinux_2_28` rather than `manylinux_2_17`, so the `fetchPypi` platform tag moves with it; 2.2.1 is still `cp37-abi3`, matching `dist`/`python = "cp37"` under `python313Packages`
- `JMComic-qt` stopped committing `src/images_rc.py` in 1.3.8, so the derivation generates it from `res/images.qrc` with `rcc -g python` (same step as PicACG) and runs an `installCheck` that decodes the bundled logo through that resource. Its upstream code already handles XDG paths. Keep `smbprotocol` available: upload connection checks import the SMBv3 backend even for local-directory targets, so a GUI-only smoke test misses this dependency. Since 1.3.5 the selection widgets render SVG labels through `PySide6.QtSvg`, which nixpkgs `pyside6` ships; `cachetools` is a hard import since `src/task/task_cache.py`, and `pillow_jxl`/`pillow_avif` stay optional (imported in `try/except`) because nixpkgs `pillow` >= 11.3 decodes AVIF natively and only the JXL plugin is packaged; 1.3.8's bundled `curl_cffi` constraint is `<=0.16.4`. The bundled `jmcomic` is kept newer than upstream's pin (1.3.8 still says `jmcomic==2.6.20`); since 2.7.11 it vendors `commonx` and no longer depends on the PyPI package, so that helper derivation was dropped
- `picacg-qt` 1.5.5.1 no longer commits `src/images_rc.py`; generate it from `res/images.qrc` with Qt's `rcc -g python` before installation. Its runtime now requires `curl-cffi` and `smbprotocol` instead of `httpx`, and the launcher uses `Setting.GetDBPath()` to seed the database in the application's XDG state directory (`$XDG_STATE_HOME/picacg-qt`, falling back to `~/.local/state`). Keep the installed-resource image check enabled via `doCheck` (the Python builder derives `doInstallCheck` from it). Since 1.5.7 it additionally imports `cachetools` unconditionally (`src/task/task_cache.py`) and `pillow_jxl`/`pillow_avif` inside `try/except` for JXL/AVIF decoding: ship `pillow-jxl-plugin`, but do not look for `pillow-avif-plugin` in nixpkgs (removed there because `pillow` >= 11.3 has native AVIF support), and keep the imports optional as upstream has them
- `LoveIwara` source-builds with `flutter350` (0.9.0 pins `flutter: 3.50.1` in `pubspec.yaml` and `flutter >=3.50.1` / `dart >=3.13.0` in the lock, and its `pubspec.yaml` now declares `0.9.0+6`, which the `postPatch` version rewrite must match — keep the build number, upstream only ever increases it); its derivation patches the sqlite3 hook (`lib/src/hook/compile/description.dart`) to use system SQLite instead of the sandboxed native-asset download and treats `sqlite3_flutter_libs 0.6.0+eol` as an empty compatibility package. The Dio `transformTimeout` enum workaround was dropped when the lock moved to Dio 5.11.0, which provides it. Since 0.9.0 `linux/frame_interp.cmake` downloads the frame-interpolation component, an ncnn release and the RIFE model at configure time, which the sandbox blocks: the derivation assembles the same layout (`frameInterpComponent` = release zip + `libncnn.so.1` by soname + `models/rife-v4.6`) and exports `FRAME_INTERP_COMPONENT_DIR` from a writable in-tree copy, because CMake installs it with `USE_SOURCE_PERMISSIONS` and a read-only store copy breaks the Flutter builder's bundle move. The vendored `pubspec.lock.json` is regenerated from upstream's lock with mirror URLs rewritten to `pub.dev` (`yq -o=json` → `jq -S` walk over `url`, trailing newline stripped), which reproduces the committed file byte-for-byte
- `context-mode` source-builds tag `v2.x` with `buildNpmPackage`, mirroring upstream's release CI: `npm ci` installs the devDependency tree (esbuild bundles every `src/` import, so the whole tree is needed), then `node build/build.mjs --out release-out` writes the self-contained bundles that are installed under `lib/node_modules/context-mode` and wrapped with `makeBinaryWrapper`. Upstream commits no lockfile, so `package-lock.json` is generated once per bump with `npm install --package-lock-only` inside the tag tree and `npmDepsHash` recomputed from it; forgetting that step fails the fixed-output `npm ci` with a hash mismatch. Nothing is loaded from `node_modules` at runtime (no `better-sqlite3`; the bundles use the built-in `node:sqlite`), so Node.js >= 24.15 is required
- `lightnovel-crawler` keeps its missing deps as local helpers in `pkgs/lightnovel-crawler.nix`. Since 4.15.2 it needs `curl-cffi>=0.17.1` (nixpkgs ships 0.16.3; the helper installs the self-contained upstream wheel with `autoPatchelfHook`), new `lncrawl-sourcelib` (plus bumped `lncrawl-scraper` 1.10.3 / `lncrawl-translator` 0.3.0), and `pyjwt`/`python-multipart`/`jinja2`; `python-jose` is gone, so the CVE-2026-120459 `knownVulnerabilities` marker was dropped. `requests` stays explicitly listed because source modules still import it even though upstream's dependency list relies on `lncrawl-scraper`
- `pkl-vscode` cannot use `buildVscodeMarketplaceExtension`: Apple ships the extension only as a GitHub release VSIX and publishes it to neither the marketplace nor open-vsx, so the artifact is pinned by `fetchurl` hash. The VSIX bundles `out/pkl-lsp.jar` (~38 MB) and the extension starts it with Java >= 22 located through `$JAVA_HOME` or `$PATH`; nothing in the derivation can supply that, so users need `jdk22` (or newer) in their profile
- `truenas-mcp` tracks the 1.0.x line: `go.mod` requires Go >= 1.27.4 and `cmd/truenas-mcp` tests assert that toolchain (`TestGoToolchainAtLeast1274`), which nixpkgs' default `go` now satisfies (1.27.4); `buildGoModule` forces `GOTOOLCHAIN=local`, so the pin must stay within what nixpkgs' `go` ships
- `fetchPixiv` intentionally uses `fetchurl` with ordered `urls` fallback rather than a single URL
- `banguminet` uses `buildDotnetModule` with a hand-generated `deps.json`; read `pkgs/banguminet/AGENTS.md` before updating
- `wechat-web-devtools-linux` source-builds the commit the rolling `continuous` release points at — upstream deletes the `continuous` branch between Electron milestones, so the release tag, not the branch name, is the stable reference (`master` is a stale NW.js-era line) — mirroring its CI (`tools/setup-wechat-devtools.sh`): 7z-extracts `resources` (app.asar + vsextensions) from the official Windows installer FOD, asar-unpacks, rebuilds native npm modules with `node-gyp --nodedir` (electron 37.10.3 headers for electron-side modules — nodegit, node-pty, @vscode/spdlog, @vscode/sqlite3; node 22.21.1 headers for node-side ones — extract-file-icon, native-keymap, native-watchdog), asar-packs with upstream's unpack globs, then applies the fix-* patches (package name, cli, skill, bootstrap/config, data-path, lazyImport, wcc/wcsc, float-pigment, webview touch-focus/mouse-leave). The Windows installer only ships the `@swc/core-win32-x64-msvc` binding, so `require('@swc/core')` fails with "Failed to load native binding" and the IDE white-screens; the derivation mirrors upstream's `@swc/core-linux-x64-gnu` step (issue #197) by extracting `swc.linux-x64-gnu.node` from the matching npm tarball into `@swc/core/`. nodegit links Electron's OpenSSL dynamically, so nixpkgs `openssl` is copied into `nodegit/vendor/openssl` and `npm_config_openssl_dir` skips the acquireOpenSSL source build. Since 2.02.2608070-2 upstream dropped its bundled node runtime: `bin/node` runs the Electron binary with `ELECTRON_RUN_AS_NODE=1`, so the derivation no longer stages `electron/node` (node headers are still needed for the node-side node-gyp modules). Since 2.02.2608080-2 the data path is unified to `<userData>/app` by prepending upstream `res/scripts/electron_main.js` to `js/electron/main.js` (the fixed `package.json` main), inlined from `tools/fix-data-path.sh`. Since the Electron 37 bump upstream also prepends `res/scripts/lazyImport.js` to `node_modules/licia/lazyImport.js` (Electron 37's V8 rejects non-configurable `arguments`/`caller` descriptors on a Proxy target), inlined from `tools/fix-lazy-import.sh`. Desktop entry is a `makeDesktopItem` mirroring upstream `res/deb.desktop` and icons come from upstream `res/icons`; native-module npm deps are pinned by hand-written lockfiles under `pkgs/wechat-web-devtools-linux/npm/` (upstream rebuilds from a floating `npm install` in `tools/rebuild-node-modules.sh` with no manifest)
- `pctx` source-builds its Rust CLI and exposes a separately released Python SDK only as `pctx.passthru.py`; read `pkgs/pctx/AGENTS.md` before updating its V8, Swagger UI, or Python build inputs. Since 1.0.0 the CLI surface was renamed (`pctx mcp …` → `pctx code-mode …`, `pctx start` → `pctx code-mode serve`), so user-facing invocations and MCP client configs that still spell the old subcommands no longer work
- `StartLive` builds the setuptools `startlive` package with upstream's `StartLive:cli` entry point; keep its upstream `requirements.txt` metadata but `dontCheckRuntimeDeps = true` because nixpkgs ships newer PySide6/cryptography/protobuf lines than the artifact pins, and wrap the generated binary for Qt plugin and library paths. Since 1.4.0 the tag ships `startlive/core/constant/_version.py` as a `0.0.0.dev0` placeholder that upstream's CI stamps, so `postPatch` writes the Nix `version` into it. The vendored `obsws-python` helper installs the upstream wheel (`fetchurl` + `format = "wheel"`) because upstream publishes no sdist
- `rea-agents` source-builds the upstream `morluto/rea` tag `rea-agents-<version>` with its pristine `package-lock.json`; the default `npm run build` now runs `prebuild` (`scripts/check-dependency-install.mjs`) and then `run-exclusive.mjs artifacts` → Turbo `artifacts:skills`, which fans out to `compile` (metadata check, TypeScript compile, and runtime bundling). `npmFlags = [ "--ignore-scripts" ]` skips install lifecycle scripts: scout confirmed frida's installer only attempts an offline toolchain download, fsevents is Darwin-only, esbuild resolves its locked Linux x64 platform binary without postinstall, and `@lydell/node-pty-linux-x64` ships its prebuilt `.node`. Keep the upstream frida dependency and lock entry unchanged. Since 6.9.0 `git` is in `nativeBuildInputs`: the root `prepare` lifecycle applies `patches/release-please+17.3.0.patch` with `git apply` while `npm pack`/`npm prune` run in `npmInstallHook`, and the pack step aborts without it. `HUSKY=0` remains belt-and-braces because lifecycle scripts are skipped; `TURBO_TELEMETRY_DISABLED=1` disables Turbo telemetry. Because that flag also skips `frida`'s `prebuild-install`, `postInstall` unpacks the version-pinned upstream release artifact (`frida-v<napi-v8-linux-x64>.tar.gz`) into `node_modules/frida/build/frida_binding.node` — the path `bindings` resolves — after asserting the locked `frida` version matches `fridaVersion`, so a lockfile bump fails the build instead of silently pairing JS with a stale binding. `postInstall` prunes the checkout to the published runtime surface (`dist`, `skills`, `bridge`, `scripts`, `native`, `third_party`, `licenses`, `node_modules`, `assets`, `mcp.json`, `npm-shrinkwrap.json`, the `.claude-plugin`/`.codex-plugin`/`.cursor-plugin` manifests, and runtime metadata/notice files). The JS is compiled from TS source; upstream's `@lydell/node-pty-linux-x64` `pty.node` and other native modules need `autoPatchelfHook` + `stdenv.cc.cc.lib`. REA rejects Python environments that are not exactly pwntools 4.15.0 / pyelftools 0.33 / unicorn 2.1.2, so the package builds a dedicated `python313` package set overriding pyelftools (sdist; its iterators gained the filter arguments the adapter subclasses) and re-points the bridges' unicorn check at the packaged 2.1.4 in `postPatch` (neither bridge imports unicorn, and a dynamic-ELF layout run is byte-identical under both), then pins that set plus every `REA_*` tool env var via `wrapProgram --set-default` on `$out/bin/rea{,-agents}` (npmInstallHook's bins exec `node scripts/rea.mjs` directly, so wrapping the `.mjs` does not work). Two variables deliberately keep their ambient names because REA reads exactly those and ships no `REA_`-prefixed alias: `GHIDRA_INSTALL_DIR` and `JAVA_HOME` (also the names the Ghidra launcher and the jadx Java probe expect). `REA_SIGROK_COMMAND` points at `sigrok-cli` 0.7.2 imported from the last nixpkgs revision that carried it (`builtins.fetchTarball` + pure-eval `system`, derivation substituted from cache.nixos.org) because `src/signals/SigrokRecordingProvider.ts` admits exactly the `sigrok-cli 0.7.2` banner plus `libsigrokdecode`, and nixpkgs' 0.8.0 is not a drop-in: libsigrok 0.6.0 scopes VCD channel names (`s` becomes `test.s`), so a decoder argument like `rx=s` no longer resolves; `ghidra` is no longer pinned: 7.0.0's `GhidraReleasePolicy` verifies the 12.2 build and admits 12.2.x or newer patches on that major (`ADMITTED_GHIDRA_MINOR_FLOOR = 2`; 12.1.x cannot compile the packaged bridge), so the wrapper points `GHIDRA_INSTALL_DIR` at nixpkgs' Ghidra (12.2) and `JAVA_HOME` at `jdk25_headless`, which 12.2 requires (`application.java.min=25`) and the jadx Java probe shares; `REA_PWNDBG_GDB` points at the packaged `gdb` so the pwndbg bridge never depends on envfs' `/usr/bin/gdb` (pwndbg itself is deliberately unwired — REA demands exactly 2026.09.15, absent from nixpkgs — as are the proprietary IDA/Hopper/JEB providers). `doInstallCheck` runs the version-gate drift alarm: `rea doctor --provider ghidra --provider jadx --format json` (REA's own policy for ghidra release line, JDK bounds, jadx jar, node runtime; a drifted provider flips its exit code) plus hand-rolled asserts mirroring bridge constants doctor does not cover — exact pwntools/pyelftools distributions (unicorn follows the packaged version), a tnetstring flow fixture decoded through the packaged mitmdump with `PROFILE` re-pointed at its version and the admitted `budgets` document upstream requires (that decode is the mitmproxy drift alarm), binwalk 3.1.x / unblob 26.6.x lines, apktool >= 2.7.0, the sigrok banner/libsigrokdecode pair, and loading the frida binding through `node`. Update the hand-rolled constants when bumping `version` — they come from upstream `bridge/` and `dist/` policy files. Since 6.7.0 the process-ownership provider spawns `ps` from `PATH`, so `procps` is wrapped onto the launcher `PATH` and placed in `nativeBuildInputs` for the installCheck doctor run. `postPatch` also rewrites REA's audited jadx-headless-mcp constants (`src/android/JadxRelease.ts`): the version becomes the packaged `jadx-headless-mcp.version`, the sha256 becomes the digest of the source-built JAR (computed during the build), and the revision comes from `jadxRevision` — bump that alongside any jadx update, otherwise Android operations fail at runtime while the build and doctor stay green. Since 6.8.0 the Node engine floor is `^22.23.4 || ^24.22.1 || >=26.12.1`; the package takes `nodejs_22` (22.23.5) because Node 26 dropped `module.stripTypeScriptTypes` mode `transform`, which 7.0.0's `metadata:check` and verifier loaders still call (`scripts/lib/verifier-source-loader.mjs`). nixpkgs `nodejs_24` is now 24.22.2 and also clears the floor, but 22 remains the lowest admitted engine. `npm run compile` drives `@tsrs/linux-x64-gnu/tsrs`, a prebuilt glibc binary whose `/lib64` interpreter does not exist in the sandbox — `preBuild` runs `autoPatchelf` on it before the build script.

## Quick Commands

```bash
# Build a package from default.nix
nix-build -A JMComic-qt

# Build from flake output
nix build .#mcp-cli
# Build the PCTX CLI and its passthru Python SDK
nix build .#pctx
nix build .#pctx.py

# Build jadx-headless-mcp and get the absolute path of its fat jar
nix build .#jadx-headless-mcp
nix build .#jadx-headless-mcp.jar --print-out-paths

# Build what CI caches
nix build --no-link $(nix eval --json .#ciPackages.x86_64-linux \
  --apply 'ps: map (p: p.drvPath) ps' | jq -r '.[] | "\(.)^*"')

# Inspect flake outputs
nix flake show

# Check nixpkgs version in the current channel setup
nix-instantiate --eval -E '(import <nixpkgs> {}).lib.version'
```

## `.agents` Inventory

### Commands

- `.agents/command/build.md`
- `.agents/command/check.md`
- `.agents/command/commit.md`
- `.agents/command/update.md`
- `.agents/command/update-all.md`

These should stay aligned with real attr names from `default.nix` and real workflows from `flake.nix` and package definitions.

### Skills

- `.agents/skill/nix-packaging/SKILL.md`

This skill should stay grounded in the packaging styles actually present in this repo, not only generic nixpkgs examples.

### Legacy `.opencode` Config

- `.opencode/opencode.jsonc` configures the provider and a remote `context7` MCP server.
- `.opencode/package.json` currently depends on `@opencode-ai/plugin`.
- `.opencode/.gitignore` excludes local dependency and lockfile state.

## Documentation Maintenance Rules

Update docs when any of the following changes:

- package exports in `default.nix`
- library exports in `lib/default.nix`
- CI behavior in `flake.nix` or `.github/workflows/build.yml`
- flake outputs or cache settings in `flake.nix`
- local omp commands, skills, or config under `.agents/`

Specific expectations:

- `README.md` should describe the current export surface and user-facing usage.
- `AGENTS.md` should describe contributor/agent workflow and source-of-truth files.
- `.agents/command/*.md` should describe current commands using actual attr names and workflows.
- `.agents/skill/nix-packaging/SKILL.md` should reflect current repo packaging patterns.

## Package `description` Rule

Every exported package's `meta.description` must match the upstream project's own
one-line pitch — never write one yourself from memory or from the package code.

When updating a package, and periodically for all packages:

1. Open the upstream repo (GitHub / GitLab / other code platform) README.
2. Take the first line or first few lines — the project's own tagline/slogan.
3. Copy the most concise sentence verbatim into `meta.description` (trim trailing
   punctuation if needed, keep the wording identical).
4. If the current `description` drifted, is stale, or never matched upstream,
   replace it with the verbatim upstream line.

Do not paraphrase, translate, or compose descriptions yourself.

## Common Pitfalls

1. **Documenting from memory instead of code**
   - Re-read `default.nix`, `lib/default.nix`, and `.agents/` before editing docs.

2. **Treating placeholders as implemented features**
   - `modules` and `overlays` are currently empty placeholders.

3. **Using stale package lists**
   - Derive package names from `default.nix`, not from old README tables or update scripts.

4. **Forgetting CI/cache filters**
   - A package being exported does not automatically mean it is cacheable.

5. **Over-generalizing packaging guidance**
   - Match the builder and style already used by the closest package in this repo.
