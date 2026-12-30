# trev's nix repository

[![check](https://trev.zip/llc/trevpkgs/actions/workflows/check.yaml/badge.svg?branch=main&logo=forgejo&logoColor=%23bac2de&label=check&labelColor=%23313244)](https://trev.zip/llc/trevpkgs/actions?workflow=check.yaml)
[![vulnerable](https://trev.zip/llc/trevpkgs/actions/workflows/vulnerable.yaml/badge.svg?branch=main&logo=forgejo&logoColor=%23bac2de&label=vulnerable&labelColor=%23313244)](https://trev.zip/llc/trevpkgs/actions?workflow=vulnerable.yaml)
[![nix user repository](https://trev.zip/llc/trevpkgs/actions/workflows/sync.yaml/badge.svg?branch=main&logo=forgejo&logoColor=%23bac2de&label=sync&labelColor=%23313244)](https://trev.zip/llc/trevpkgs/actions?workflow=sync.yaml)

Extra [packages](#packages), [bundlers](#bundlers), [images](#images) and [libs](#libs) for [nix](https://nixos.org/)

## Packages

Packages are [cached](#cache) and kept up-to-date automatically. Available here or the [Nix User Repository](https://nur.nix-community.org/repos/trev/).

### [blood](https://github.com/anomalyco/blood)

Fast systems programming language that compiles to native code and WebAssembly; includes the compiler and CLI

```elm
nix run github:spotdemo4/trevpkgs#blood
```

### [bumper](https://trev.zip/llc/bumper)

Version bumper for projects using git and semantic versioning

```elm
nix run github:spotdemo4/trevpkgs#bumper
```

### [burrito](https://github.com/burrito-elixir/burrito)

Wrap your application in a BEAM Burrito; used by [mkGleamBurrito](#mkgleamburrito)

```nix
nativeBuildInputs = with pkgs.beamPackages; [
  burrito
];
```

### [catppuccin-gtk](https://github.com/Fausto-Korpsvart/Catppuccin-GTK-Theme)

Catppuccin theme for GTK

```nix
gtk = {
  enable = true;
  theme = {
    package = pkgs.trev.catppuccin-gtk.override {
      themeVariants = [ "sky" ];
      colorVariants = [ "dark" ];
    };
    name = "Catppuccin-Sky-Dark";
  };

  # https://raw.githubusercontent.com/nix-community/home-manager/f2d3e04e278422c7379e067e323734f3e8c585a7/modules/misc/news/2025/11/2025-11-26_11-55-28.nix
  gtk4.theme = config.gtk.theme;
};
```

### [catppuccin/zen-browser](https://github.com/catppuccin/zen-browser)

Catppuccin theme for Zen Browser

Using with [`0xc000022070/zen-browser-flake`](https://github.com/0xc000022070/zen-browser-flake):

```nix
programs.zen-browser.profiles.default = {
  userChrome = builtins.readFile "${pkgs.trev.catppuccin-zen-browser}/Mocha/Sky/userChrome.css";
  userContent = builtins.readFile "${pkgs.trev.catppuccin-zen-browser}/Mocha/Sky/userContent.css";
};
```

### [chrome-devtools-mcp](https://github.com/ChromeDevTools/chrome-devtools-mcp)

Chrome DevTools for coding agents

```elm
nix run github:spotdemo4/trevpkgs#chrome-devtools-mcp
```

### [cliproxyapi](https://github.com/router-for-me/CLIProxyAPI)

Proxy server providing OpenAI-compatible APIs for CLI models

```elm
nix run github:spotdemo4/trevpkgs#cliproxyapi
```

### [duckdb](https://github.com/duckdb/duckdb)

Embeddable SQL OLAP Database Management System

```elm
nix run github:spotdemo4/trevpkgs#duckdb
```

Extensions are built with nix rather than downloaded at runtime with `INSTALL`. The in-tree `autocomplete`, `icu`, `json`, `tpcds` and `tpch` extensions are enabled by default; out-of-tree extensions can be enabled with an override:

```nix
pkgs.trev.duckdb.override {
  withHttpfs = true;
  withPostgresScanner = true;
  withSpatial = true;
};
```

- out-of-tree: `withAvro`, `withAws`, `withAzure`, `withDucklake`, `withEncodings`, `withExcel`, `withFts`, `withHttpfs`, `withIceberg`, `withInet`, `withMysqlScanner`, `withOdbcScanner`, `withPostgresScanner`, `withQuack`, `withSpatial`, `withSqliteScanner`, `withSqlsmith`, `withVss`
- drivers: `withJdbc`, `withOdbc`

Out-of-tree extensions are built as loadable extensions against the default duckdb, so enabling them does not rebuild duckdb; the `duckdb` binary finds them through `DUCKDB_NIX_EXTENSION_DIRECTORIES`, which programs linking `libduckdb` can set to `duckdb.extensionDirectory`. `spatial`, `vss` and `odbc_scanner` are not autoloaded and need `LOAD`. Static builds (`pkgsStatic`) compile every extension into the binary, except `odbc_scanner` which is unsupported.

Out-of-tree extensions are pinned to the commits the duckdb release builds (`.github/config/extensions` in the duckdb source), with the patches it applies from `.github/patches/extensions`. `packages/duckdb/update.sh` updates duckdb and the extension pins together.

### [fetch-hash](https://trev.zip/llc/trevpkgs/src/branch/main/packages/fetch-hash)

Fetch the hashes of remote files

```elm
nix run github:spotdemo4/trevpkgs#fetch-hash
```

### [fix-hash](https://github.com/spotdemo4/nix-fix-hash)

Nix hash fixer

```elm
nix run github:spotdemo4/trevpkgs#fix-hash
```

### [flake-release](https://trev.zip/llc/flake-release)

Flake package releaser

```elm
nix run github:spotdemo4/trevpkgs#flake-release
```

### [gleescript](https://github.com/lpil/gleescript)

Bundles your Gleam-on-Erlang project into an escript

```elm
nix run github:spotdemo4/trevpkgs#gleescript
```

### [go-latest](https://go.dev)

Go programming language; latest patch release, ahead of nixpkgs. `go_1_27-latest` and `go_1_26-latest` track the latest patch release of each supported minor version, `go-latest` is the one for nixpkgs' `go_latest`. Each falls back to nixpkgs' go once it catches up, and `go-latest` falls back to nixpkgs' `go_latest` when it moves to a newer minor version

```nix
packages = with pkgs.trev; [
  go
];
```

### [go-over](https://github.com/bwireman/go-over)

A tool to audit Erlang & Elixir dependencies

```elm
nix run github:spotdemo4/trevpkgs#go-over
```

### [helium](https://github.com/imputnet/helium-linux)

Private, fast, and honest web browser

```elm
nix run github:spotdemo4/trevpkgs#helium
```

### [igsc](https://github.com/intel/igsc)

Intel graphics system firmware update library

```elm
nix run github:spotdemo4/trevpkgs#igsc
```

### [kagimcp](https://github.com/kagisearch/kagimcp)

Model Context Protocol (MCP) server for Kagi Search

```elm
nix run github:spotdemo4/trevpkgs#kagimcp
```

### [kotlin-lsp](https://github.com/Kotlin/kotlin-lsp)

Kotlin Language Server

```elm
nix run github:spotdemo4/trevpkgs#kotlin-lsp
```

### [libvmaf-latest](https://github.com/Netflix/vmaf)

Perceptual video quality assessment based on multi-method fusion (VMAF); latest version

```nix
buildInputs = with pkgs.trev; [
  libvmaf
];
```

### [libwtf](https://github.com/andrewmd5/libwtf)

C WebTransport over HTTP/3 library built on MsQuic

```nix
buildInputs = with pkgs.trev; [
  libwtf
];
```

### [modal](https://pypi.org/project/modal)

Provides convenient, on-demand access to serverless cloud compute from Python scripts on your local computer

```nix
buildInputs = with pkgs.python3Packages; [
  modal
];
```

### [niks3-latest](https://github.com/Mic92/niks3)

S3-backed Nix binary cache with garbage collection; latest commit on main

```elm
nix run github:spotdemo4/trevpkgs#niks3-latest
```

### [nix-scan](https://github.com/spotdemo4/nix-scan)

Nix vulnerability scanner

```elm
nix run github:spotdemo4/trevpkgs#nix-scan
```

### [nvtop-exporter](https://github.com/spotdemo4/nvtop-exporter)

Prometheus exporter for nvtop

```elm
nix run github:spotdemo4/trevpkgs#nvtop-exporter
```

### [opengrep](https://github.com/opengrep/opengrep)

Static code analysis engine to find security issues in code

```elm
nix run github:spotdemo4/trevpkgs#opengrep
```

### [paper-mono](https://github.com/paper-design/paper-mono)

Beautiful monospace font for design and code by Paper

```nix
fonts.packages = with pkgs.trev; [
  paper-mono
];
```

### [pnpm-latest](https://github.com/pnpm/pnpm)

Fast, disk space efficient package manager for JavaScript; latest release, built from source ahead of nixpkgs' `pnpm_12`

```nix
packages = with pkgs.trev; [
  pnpm
];
```

### [protoc-gen-connect-openapi](https://github.com/sudorandom/protoc-gen-connect-openapi)

Protobuf plugin for generating OpenAPI specs matching the Connect RPC interface

- pending nixpkgs [NixOS#398495](https://github.com/NixOS/nixpkgs/pull/398495)

```elm
nix run github:spotdemo4/trevpkgs#protoc-gen-connect-openapi
```

### [pysentry](https://github.com/nyudenkov/pysentry)

Scans your Python dependencies for known security vulnerabilities

```elm
nix run github:spotdemo4/trevpkgs#pysentry
```

### [qsvenc](https://github.com/rigaya/QSVEnc)

QSV high-speed encoding performance experiment tool

```elm
nix run github:spotdemo4/trevpkgs#qsvenc
```

### [renovate](https://github.com/renovatebot/renovate)

Cross-platform dependency update tool, with patches for nix

- patched with [renovate#45258](https://github.com/renovatebot/renovate/pull/45258) to support flake input updates
- patched to update the `rev` and `ref` attributes of flake inputs

```elm
nix run github:spotdemo4/trevpkgs#renovate
```

### [shellhook](https://trev.zip/llc/shellHook)

Shell hook for nix development shells

Displays info about the environment and creates a pre-push hook that runs `nix flake check`

```nix
devShells.x86_64-linux.default = pkgs.mkShell {
  shellHook = pkgs.shellhook.ref;
};
```

### [trev-mono](https://trev.zip/llc/trev-mono)

[Paper Mono](#paper-mono), patched for coding

```nix
fonts.packages = with pkgs.trev; [
  trev-mono
];
```

### [uv-build-latest](https://pypi.org/project/uv-build)

Build backend for uv; latest version

```nix
build-system = with pkgs.python3Packages; [
  setuptools
  uv-build-latest
];
```

### [xdg-desktop-portal-hyprland](https://github.com/hyprwm/xdg-desktop-portal-hyprland)

xdg-desktop-portal backend for Hyprland, with RemoteDesktop and Clipboard support

- built from [a fork](https://github.com/spotdemo4/xdg-desktop-portal-hyprland) with [xdg-desktop-portal-hyprland#428](https://github.com/hyprwm/xdg-desktop-portal-hyprland/pull/428), its keyboard fixes, and the Clipboard portal

```nix
programs.hyprland.portalPackage = pkgs.trev.xdg-desktop-portal-hyprland;
```

### [xdg-desktop-portal-luminous](https://github.com/waycrate/xdg-desktop-portal-luminous)

xdg-desktop-portal backend for wlroots based compositors, providing screenshot and screencast

```nix
xdg.portal.extraPortals = with pkgs.trev; [
  xdg-desktop-portal-luminous
];
```

### [yt-dlp](https://github.com/yt-dlp/yt-dlp)

A feature-rich command-line audio/video downloader; unstable version

```elm
nix run github:spotdemo4/trevpkgs#yt-dlp
```

### [zed-blood](https://github.com/anomalyco/blood/tree/dev/editors/zed)

[Blood](https://github.com/anomalyco/blood) language support for the Zed editor, which isn't in the extension registry yet

Using with [`nix-community/home-manager`](https://github.com/nix-community/home-manager):

```nix
xdg.dataFile."zed/extensions/installed/blood".source = pkgs.trev.zed-blood;
```

### [zig-protobuf](https://github.com/Arwalk/zig-protobuf)

A protobuf 3 implementation for zig

```elm
nix run github:spotdemo4/trevpkgs#zig-protobuf
```

## Images

Docker container images

### nix ([nixos/nix](https://hub.docker.com/r/nixos/nix))

```sh
nix build github:spotdemo4/trevpkgs#images.x86_64-linux.nix &&
docker load -i result
```

### ffmpeg ([linuxserver/ffmpeg](https://hub.docker.com/r/linuxserver/ffmpeg))

```sh
nix build github:spotdemo4/trevpkgs#images.x86_64-linux.ffmpeg &&
docker load -i result
```

## Bundlers

A collection of [nix bundlers](https://nix.dev/manual/nix/latest/command-ref/new-cli/nix3-bundle)

### image

A better alternative to `github:NixOS/bundlers#toDockerImage` that also sets `org.opencontainers.image` labels according to the packages `meta` attributes

```elm
nix bundle --bundler github:spotdemo4/trevpkgs#image
```

### appimage

An alternative to [`ralismark/nix-appimage`](https://github.com/ralismark/nix-appimage) that uses bwrap to create compressed AppImages

```elm
nix bundle --bundler github:spotdemo4/trevpkgs#appimage
```

## Libs

### mkFlake

Utility function to simplify creating flakes.

- Imports nixpkgs and adds all the [overlays](#overlays), including [static-pie](#static-pie) and [mingw](#mingw)
- Inserts system attributes where necessary (like [flake-utils.lib.eachDefaultSystem](https://github.com/numtide/flake-utils))
- Creates cross-compiled sub-derivations for `packages`, `images` and `appimages`
- Adds every package to `checks` as `package_<name>`, so `nix flake check` builds them

```nix
outputs = { trev, ... }:
  trev.libs.mkFlake (
    system: pkgs: {
      packages.default = pkgs.rustPlatform.buildRustPackage (
        final: with pkgs.lib; {
          name = "rust-example";
          src = fileset.toSource {
            root = ./.;
            fileset = fileset.unions [
              ./Cargo.lock
              ./Cargo.toml
              (fileset.fileFilter (file: file.hasExt "rs") ./.)
            ];
          };
          cargoLock.lockFile = ./Cargo.lock;
        }
      );
    }
  );
```

To build `rust-example` into a statically linked binary:

```sh
nix build .#default.x86_64-unknown-linux-musl
```

To build `rust-example` into a different architecture:

```sh
nix build .#default.aarch64-unknown-linux-gnu
```

Linux builders also automatically attempt macOS cross-compilation using the Apple SDK packaged by nixpkgs:

```sh
nix build .#default.arm64-apple-darwin
```

Darwin cross-compilation is best-effort per package. Target binaries cannot run on the Linux builder, so builds and checks must inspect them without executing them. For target-specific package logic, use `pkgs.stdenv.hostPlatform`; the `system` callback argument remains the build system.

Every package has an attribute for each target, and targets the package isn't available on are `null`. Cross packages are only evaluated when you read their attribute, so check for `null` rather than using `package ? <target>`.

Packages and dev shells that aren't available on a system are left out of its outputs. Ones that fail to evaluate are kept with a warning, and throw their own error when used.

View all possible cross-compilation targets with:

```sh
nix flake show
```

Packages are added to `checks` with a `package_` prefix. A check with the same name in `checks` takes precedence. Building a package only runs its tests when `doCheck` is enabled.

To skip one package, set `passthru.packageCheck = false`. It stays in `checks` as a stub that `nix flake check` doesn't build:

```nix
packages.default = pkgs.hello.overrideAttrs (old: {
  passthru = (old.passthru or { }) // {
    packageCheck = false;
  };
});
```

To build a package differently in the checks, such as without slow optimizations, replace it in `checkPackages`, an [overlay](https://nixos.org/manual/nixpkgs/stable/#chap-overlays) on `packages`. Make `packages` a function, and packages that take their dependencies from its argument are built with the replacements too:

```nix
trev.libs.mkFlake (
  system: pkgs: {
    packages = final: {
      library = pkgs.callPackage ./library { };
      app = pkgs.callPackage ./app { inherit (final) library; };
    };

    # package_library and package_app use this library, unlike `nix build .#app`
    checkPackages = final: prev: {
      library = prev.library.override { lto = false; };
    };
  }
);
```

`self.checkPackages.${system}` has the packages as the checks build them, for other checks and dev shells to use. The replacements apply to their cross-compiled variants too.

`final` has the packages built for `system`, also while cross-compiling, with a cross-compiled package as an attribute of the native one, such as `final.library.aarch64-unknown-linux-gnu`. Prefer it to `self.packages.${system}` in `packages`: it includes the packages that aren't available on `system`, so packages can read each other's `version` and `meta` without infinite recursion.

To skip all packages, override `packageChecks`:

```nix
trev.libs.mkFlake.override { packageChecks = false; } (
  system: pkgs: {
    # ...
  }
);
```

### mkImage

Creates a `docker save`-formatted image for a given `src`. Other attributes will be passed to [`dockerTools.buildLayeredImage`](https://ryantm.github.io/nixpkgs/builders/images/dockertools/#ssec-pkgs-dockerTools-buildLayeredImage)

```nix
images.default = pkgs.mkImage {
  src = self.packages.${system}.default;
  contents = with pkgs; [ dockerTools.caCertificates ];
};
```

```sh
nix build .#images.x86_64-linux.default
docker load -i result
```

### mkAppImage

Creates an [AppImage](https://appimage.org/) for a given `src`. `squashfsArgs` can be used to modify the compression.

```nix
appimages.default = pkgs.mkAppImage {
  src = self.packages.${system}.default;
};
```

```sh
nix build .#appimages.x86_64-linux.default
```

### mkChecks & mkCheck

Utility function to simplify creating flake [checks](https://nix.dev/manual/nix/latest/command-ref/new-cli/nix3-flake-check.html). Can take an `src` pointing to a derivation, a `root` pointing to a directory, or neither for checks that do not need a source.

A check with a derivation as `src` runs in the package's build environment, after its build hooks (so mkRustPackage and mkSwiftPackage restore their cached dependencies). It keeps the package's check inputs only when the package sets `doCheck` (even when cross-compiling, where nixpkgs drops them), and its install check inputs only when its install check runs, so it sees the same inputs as the package and doesn't rebuild the cached dependencies. With mkSwiftPackage, it follows `swiftpmArtifacts` instead, whose check can run without the package's (`swiftpmArtifactsArgs.doCheck`). Add anything else with `packages` (with mkSwiftPackage, a package with headers changes the C flags of the dependencies, which are then compiled again).

Directories can be filtered with `files`, `filter`, `ignore` and `include`. The order is:
`root`/`files` -> `filter` applied -> `ignore`'d file(s) removed -> `include` file(s) added

`filter`'s `file` attributes are inherited from [fileset.fileFilter](https://nixos.org/manual/nixpkgs/stable/#function-library-lib.fileset.fileFilter)

```nix
checks = pkgs.mkChecks {
  rust = {
    src = self.packages.${system}.default;
    packages = with pkgs; [
      rustfmt
      clippy
    ];
    script = ''
      cargo test --offline
      cargo fmt --check
      cargo clippy --offline -- -D warnings
    '';
  };

  tombi = {
    root = ./.;
    filter = file: file.hasExt "toml";
    packages = with pkgs; [
      tombi
    ];
    forEach = ''
      tombi format --offline --check "$file"
      tombi lint --offline --error-on-warnings "$file"
    '';
  };
};
```

Checks can be grouped into their own files. A path to a `.nix` file (or a directory containing `checks.nix`) adds each check in that file, prefixed with the group's name. Check files are called like [`callPackage`](https://nix.dev/tutorials/callpackage.html), so they can ask for anything in `pkgs` (including `pkgs` itself), and can contain more groups. Use `callChecks` to pass arguments that aren't in `pkgs`:

```nix
checks = pkgs.mkChecks {
  # node-eslint, node-prettier
  node = ./web/checks.nix;

  # rust-test, ... from ./rust/checks.nix
  rust = pkgs.callChecks ./rust { inherit self; };
};
```

```nix
# ./rust/checks.nix
{
  pkgs,
  self,
}:
{
  test = {
    src = self.packages.${pkgs.stdenv.hostPlatform.system}.default;
    script = "cargo test --offline";
  };
}
```

To find groups, `mkChecks` evaluates every check value when the check names are listed, on every system. Flake commands list the outputs of every system, so a check that fails to evaluate on one system (for example, a package that is missing on darwin) breaks `nix fmt`, `nix build`, and `nix flake check` on all of them. A check must evaluate on every system, or be wrapped so that it does. An attrset with `src = …` is fine, since `src` isn't evaluated until the check is built:

```nix
checks = pkgs.mkChecks {
  # fails on systems without the package, even when listing linux checks
  server = self.packages.${system}.server;

  # only evaluates self.packages.${system}.server when built
  server-test = {
    src = self.packages.${system}.server;
    script = "go test ./...";
  };
};
```

There's no need to inherit packages into `checks`: [`mkFlake`](#mkflake) already adds each package as a `package_<name>` check.

`mkCheck` builds a single check, taking the same attributes as an entry in `mkChecks`:

```nix
pkgs.mkCheck "shellcheck" {
  root = ./.;
  filter = file: file.hasExt "sh";
  packages = [ pkgs.shellcheck ];
  script = ''
    shellcheck "$file"
  '';
}
```

### mkApps

Utility function to simplify creating flake [apps](https://nix.dev/manual/nix/latest/command-ref/new-cli/nix3-run.html).
Strings are shorthand for an app script. Structured entries accept `script`, optional `packages`, and optional
`inputsFrom`. Like `pkgs.mkShell`, `inputsFrom` collects and flattens each derivation's `buildInputs`,
`nativeBuildInputs`, `propagatedBuildInputs`, and `propagatedNativeBuildInputs` into the app's runtime `PATH`.

```nix
let
  devShell = pkgs.mkShell {
    packages = with pkgs; [
      go
      buf
    ];
  };
in
{
  devShells.default = devShell;

  apps = pkgs.mkApps {
    default = "go run .";
    configure = {
      inputsFrom = [ devShell ];
      script = "buf generate";
    };
  };
}
```

```sh
nix run
nix run .#configure
```

### mkRustPackage

Wraps [`rustPlatform.buildRustPackage`](https://nixos.org/manual/nixpkgs/stable/#compiling-rust-applications-with-cargo), building dependencies in a separate derivation (`cargoArtifacts`) from a stubbed copy of the workspace. Source changes and version bumps only rebuild the workspace crates. Dependencies are vendored from `Cargo.lock`, so `cargoHash` isn't needed. The check phase also runs in the dependency derivation, against the stubs, so the dependencies of custom check commands (e.g. `cargo clippy`) are built there too. `cargoArtifactsArgs` can be used to modify the dependency derivation, e.g. overriding `checkPhase` if it needs other source files.

```nix
pkgs.mkRustPackage (finalAttrs: {
  pname = "rust-pkg";
  version = "1.0.0";
  src = ./.;
});
```

### mkGoModule

Wraps [`buildGoModule`](https://nixos.org/manual/nixpkgs/stable/#sec-language-go), building the vendored dependencies in a separate derivation (`goCache`) and restoring its build cache. Source changes and version bumps only rebuild the main module's packages. The dependency derivation only uses `vendor/modules.txt` and the vendor directory, which is named without the version, so it only changes when the dependencies do. `proxyVendor` isn't supported. `goCacheArgs` can be used to modify the dependency derivation.

Either `vendorHash` or `modules` is required. `modules` points to a `gomod2nix.toml` generated by [gomod2nix](https://github.com/nix-community/gomod2nix), each module is fetched with its hash and `vendorHash` is ignored. `go.mod` and local replacements are read from `src` during evaluation. Without the main module's sources every package of the modules is listed in `vendor/modules.txt`, generate it with `gomod2nix generate --with-deps` so only the imported packages are built in `goCache`.

Dependencies of tests are cached for the build directory used on Linux, on Darwin they're rebuilt in the check phase.

It's built with [`go-latest`](#go-latest), `go` replaces it, e.g. with `pkgs.trev.go_1_26` or `pkgs.go_1_26`. It can't depend on `finalAttrs`, and like nixpkgs' builders it runs on the build platform, so use `pkgs.buildPackages` when cross compiling.

Go names binaries after their package's directory, so when `meta.mainProgram` is set and a single binary is installed, it's renamed to `meta.mainProgram`.

On Linux, binaries are built as position-independent executables (`-buildmode=pie`) for ASLR when cgo is enabled. On static platforms (`pkgsStatic`) they're linked as static PIE binaries by the external linker. With `CGO_ENABLED = 0` Go's own linker is used, which can't build static PIE binaries, so they're left static. Static 32-bit ARM binaries are also left static, as gcc can't link static PIE binaries for it. Set `pie = false` to disable it.

```nix
pkgs.mkGoModule (finalAttrs: {
  pname = "go-pkg";
  version = "1.0.0";
  src = ./.;
  vendorHash = "sha256-...";
  meta.mainProgram = "go-pkg";
});

pkgs.mkGoModule (finalAttrs: {
  pname = "go-pkg";
  version = "1.0.0";
  src = ./.;
  modules = ./gomod2nix.toml;
  go = pkgs.trev.go_1_26;
});
```

### mkUvPackage

Builds a Python project that locks its dependencies with [uv](https://docs.astral.sh/uv/), installing the exact wheels in `uv.lock` into a virtual environment at `$out`, so a hash isn't needed. The lock is read from `src` during evaluation, `lock` can point to it elsewhere, e.g. to avoid import from derivation. One wheel is picked per package for the interpreter (`python`, `python3` by default) and platform from the tags in its filename, fetched with the hash in the lock, and uv installs them offline, evaluating the lock's markers and checking every hash again. `pname` and `version` default to the project's in the lock.

Packages that only have sdists, or no wheel for the platform (e.g. musllinux only), aren't supported unless the lock's markers exclude them. `overrides.<name>` replaces one with a nixpkgs Python package (the wheel in its `dist` output is installed), a wheel or a directory of wheels. Git, URL and path dependencies aren't supported.

The project is built with its build backend from nixpkgs, as `uv.lock` doesn't lock build systems. The packages are picked from the requirements in `[build-system]` of `pyproject.toml` (`uv_build` is `uv-build-latest`), without checking their versions, or set with `build-system`. Virtual projects (without a build system) aren't built, only their dependencies are installed.

Checks are enabled by default (`doCheck`), running `pytest` when it's installed. They run in a separate environment with the dependency `groups` and `extras`, activated at the end of the build phase, so `$out` only has the runtime dependencies (and `extras`). On Linux, native extensions are patched with `autoPatchelfHook`, for libraries that manylinux wheels don't bundle (libstdc++ is added to `buildInputs`).

```nix
pkgs.mkUvPackage (finalAttrs: {
  pname = "python-pkg";
  version = "1.0.0";
  src = ./.;
  python = pkgs.python314;
  groups = [ "dev" ];
  meta.mainProgram = "python-pkg";
});
```

### mkUvEnv

Builds a virtual environment from `uv.lock` the same way as `mkUvPackage`, for development shells and checks that need the dependencies, e.g. type checkers in the sandbox. Only the dependencies, the dependency `groups` and the `extras` are installed, the project isn't built. `python`, `overrides` and the supported packages are the same as `mkUvPackage`'s. Its main program is `python`.

With `editableRoot`, the project is also installed editable with a copy of nixpkgs' `mkPythonEditablePackage`: a `.pth` file adds the root to `sys.path`, expanding environment variables when Python starts, and the entry points in `pyproject.toml` are installed.

Only `uv.lock` and `pyproject.toml` are inputs, so with a path as `src` the environment doesn't change with the other files. They can be passed as `lock` and `pyproject` instead of `src`.

```nix
pkgs.mkUvEnv {
  src = ./.;
  python = pkgs.python314;
  groups = [ "dev" ];
  editableRoot = "$REPO_ROOT/src";
};
```

### mkSwiftPackage

Builds a [Swift](https://www.swift.org/) package with `swiftPackages.stdenv` and nixpkgs' SwiftPM hooks, fetching the dependencies from `Package.resolved`, so a hash isn't needed. `Package.resolved` doesn't record content hashes, but it pins every dependency to a git commit, so each one is fetched with `builtins.fetchGit` during evaluation (only that commit). The binary cache can't serve fetches made during evaluation. The lock is read from `src` during evaluation, `resolved` can point to it elsewhere, e.g. to avoid import from derivation. The dependency derivation is named without the version, and only changes with the pins. Packages without dependencies (no `Package.resolved`) are supported.

Only git dependencies are supported. Dependencies with binary targets (XCFrameworks and artifact bundles) fail during evaluation, as their checksums are in the dependency's manifest rather than in `Package.resolved`. `swiftpmDepsHash` fetches the dependencies with nixpkgs' `fetchSwiftPMDeps` instead, which supports binary targets and reads nothing from `src` during evaluation. Set it to `""` to get the hash from the mismatch, or generate it with `prefetch-swiftpm-deps Package.resolved`.

Checks are enabled by default (`doCheck`), running `swift test` when the package has a test target. It runs in its own scratch path (`.build-test`), since it rebuilds every module with testing enabled, so the executables installed to `$out/bin` are the build phase's.

On Linux, the dependencies are compiled in a separate derivation (`swiftpmArtifacts`) and its `.build` directory is restored before the build, so source changes and version bumps only rebuild the package's own targets. It builds a copy of the source with only the manifests (`Package.swift` and its `Package@swift-*.swift` variants, of the package and local packages) and module maps, and writes an empty stub for every target, so it only changes with the manifests and the pins. The check phase runs there too, against the stubs, so the dependencies of the tests are cached as well. It can't rely on other source files then, override it with `swiftpmArtifactsArgs.checkPhase` if it does. SwiftPM records absolute paths, so on Darwin, where every build runs in a different directory, and with `swiftpmDepsHash`, which reads nothing from `src` during evaluation, the dependencies are compiled with the package instead. Set `swiftpmArtifacts = null` to do that everywhere.

The SwiftPM hook passes the include and library directories of every input to the compiler, so SwiftPM compiles the dependencies' C targets again when the artifacts and the package see different inputs with headers. The install check's inputs are added to the artifacts for that reason (without running the install check). Keep the others the same too: with `swiftpmArtifactsArgs.doCheck = true` and `doCheck = false`, the check inputs are only in the artifacts' environment, so the package compiles the dependencies again. A check built from the package (`src = package`) has the check and install check inputs where the artifacts run those checks, and compiles the dependencies again if its `packages` have headers. It takes the inputs from the package, so `swiftpmArtifactsArgs` shouldn't change them.

```nix
pkgs.mkSwiftPackage (finalAttrs: {
  pname = "swift-pkg";
  version = "1.0.0";
  src = ./.;
  meta.mainProgram = "swift-pkg";
});

pkgs.mkSwiftPackage (finalAttrs: {
  pname = "swift-pkg";
  version = "1.0.0";
  src = fetchFromGitHub { ... };
  swiftpmDepsHash = "sha256-...";
});
```

### mkBloodPackage

Builds a [Blood](https://github.com/anomalyco/blood) executable with `blood build --release`, using the [`blood`](#blood) package (`blood` replaces it). Dependencies are fetched from `package.lock`, so a hash isn't needed. It pins every dependency to a git commit, so each one is fetched with `builtins.fetchGit` during evaluation (only that commit), and blood checks its content hash in the build. The binary cache can't serve fetches made during evaluation. The lock is read from `src` during evaluation, `lock` can point to it elsewhere, e.g. to avoid import from derivation. The dependency derivation is named without the version, and only changes with the pins. Packages without dependencies (no `package.lock`) are supported.

`bloodDepsHash` fetches the dependencies with `blood pkg fetch` instead, so nothing is read from `src` during evaluation. Set it to `""` to get the hash from the mismatch. It also checks that the tags in `package.lock` are still on the pinned commits, which are otherwise trusted.

The `entry` in `package.blood` is built, and installed as `meta.mainProgram` (`pname` by default). `entry` sets another one, which is required for workspaces. `bloodBuildFlags` and `bloodTestFlags` are passed to `blood build` and `blood test`. Libraries that are linked with `ffi` come from `buildInputs`.

Checks are enabled by default (`doCheck`), running `blood test` when the package has tests. It can't test other platforms, so they're skipped when cross-compiling, including for `pkgsStatic`.

On Linux, it cross-compiles to x86_64 and aarch64, with glibc or musl. musl executables are always static, but not position-independent. Blood targets x86-64-v3 (AVX2) and ARMv8.2 CPUs by default, set `env.BLOOD_CPU = "generic"` to support older ones.

```nix
pkgs.mkBloodPackage (finalAttrs: {
  pname = "blood-pkg";
  version = "1.0.0";
  src = ./.;
});

pkgs.mkBloodPackage (finalAttrs: {
  pname = "blood-pkg";
  version = "1.0.0";
  src = fetchFromGitHub { ... };
  bloodDepsHash = "sha256-...";
  entry = "app.main";
  buildInputs = [ pkgs.zlib ];
});
```

### mkNimPackage

Builds a [Nim](https://nim-lang.org/) package with nixpkgs' `buildNimPackage`, fetching the dependencies from nimble's `nimble.lock`, so neither a hash nor nim_lk's `lock.json` is needed. `nimble.lock` doesn't record content hashes nix can check, but it locks every package to a git commit, so each one is fetched with `builtins.fetchGit` during evaluation (only that commit). The binary cache can't serve fetches made during evaluation. The packages that tasks require (`taskRequires`, such as a test framework) are fetched too. The lock is read from `src` during evaluation, `lock` can point to it elsewhere, e.g. to avoid import from derivation. The dependency derivation (`nimbleDeps`) is named without the version, and only changes with the lock. Packages without dependencies (no `nimble.lock`) are supported.

Only git dependencies are supported. A package's `srcDir` is read from its `.nimble` file, and a `?subdir=` in its URL is followed. The configure phase adds a path switch for each package to `config.nims`, so every `nim` command in the build finds them, including in a check with the package as `src`. nixpkgs' `nimOverrides` are applied for the locked packages they name, adding the C libraries some of them need, and `-d:NimblePkgVersion` is set to `version`, as nimble does.

The `bin` programs of the `.nimble` file are built and installed. A library has no `bin`, and installs nothing unless `nimCopySources = true` installs its source. Checks are enabled by default (`doCheck`), running each `tests/t*.nim` with `nim r`, and are skipped when cross-compiling. It cross-compiles like `buildNimPackage`, with the target's C compiler.

```nix
pkgs.mkNimPackage (finalAttrs: {
  pname = "nim-pkg";
  version = "1.0.0";
  src = ./.;
  meta.mainProgram = "nim_pkg";
});

pkgs.mkNimPackage (finalAttrs: {
  pname = "nim-lib";
  version = "1.0.0";
  src = fetchFromGitHub { ... };
  lock = ./nimble.lock;
  nimCopySources = true;
});
```

### bufFetchDeps & bufHook

Creates a fixed-output derivation for [buf](https://buf.build/) dependencies

```nix
pkgs.stdenv.mkDerivation (finalAttrs: {
  pname = "protobuf-pkg";
  version = "1.0.0";
  src = ./.;

  bufDeps = pkgs.bufFetchDeps {
    inherit (finalAttrs) pname version src;
    hash = "...";
  };

  nativeBuildInputs = with pkgs; [
    bufHook
  ];
});
```

### mkGleamPackage

Builds a [gleam](https://gleam.run/) package with `gleamErlangHook` or `gleamJavascriptHook` (`gleamTarget`, `erlang` by default), fetching the dependencies from `manifest.toml`, so a hash isn't needed. The manifest is read from `src` (in `gleamRoot`) during evaluation, `manifest` can point to it elsewhere, e.g. to avoid import from derivation. Hex packages are fetched with their checksums, git packages with `builtins.fetchGit`. The dependency derivation is named without the version, and only changes with the manifest and the `gleam.toml` of local packages.

`gleamDepsHash` fetches the dependencies with `gleamFetchDeps` instead, so nothing is read from `src` during evaluation, like `cargoHash` or `vendorHash`. Set it to `""` to get the hash from the mismatch, and pass `--custom-dep=gleamDeps` to nix-update (`--subpackage` looks for the hash in `mkGleamPackage`).

```nix
pkgs.mkGleamPackage (finalAttrs: {
  pname = "gleam-pkg";
  version = "1.0.0";
  src = ./.;
});

pkgs.mkGleamPackage (finalAttrs: {
  pname = "gleam-pkg";
  version = "1.0.0";
  src = fetchFromGitHub { ... };
  gleamDepsHash = "sha256-...";
});
```

`gleamLibrary = true` builds a library with `gleam build` and `gleam docs build`, and installs its HTML docs to `$out` instead of an executable. Checks are enabled by default (`doCheck`), running `gleam test` when `test/<name>_test.gleam` exists.

```nix
pkgs.mkGleamPackage (finalAttrs: {
  pname = "gleam-lib";
  version = "1.0.0";
  src = ./.;
  gleamLibrary = true;
});
```

`beamPackages` sets the erlang and rebar3 used to build with the erlang target, e.g. to use another OTP version.

```nix
pkgs.mkGleamPackage (finalAttrs: {
  pname = "gleam-pkg";
  version = "1.0.0";
  src = ./.;
  beamPackages = pkgs.beamMinimal29Packages;
});
```

### gleamFetchDeps, gleamErlangHook & gleamJavascriptHook

- Creates a fixed-output derivation for [gleam](https://gleam.run/) dependencies
- Builds with either erlang (`gleamErlangHook`) or Javascript (`gleamJavascriptHook`)
- `gleamConfigHook` runs after configure, setting up the dependencies, `HOME` and `REBAR_CACHE_DIR`
- `gleamBuildPhase`, `gleamCheckPhase` and `gleamInstallPhase` are used when `buildPhase`, `checkPhase` or `installPhase` aren't set, and can be disabled with `dontUseGleamBuild`, `dontUseGleamCheck` and `dontUseGleamInstall`
- Builds an executable, or a library and its docs with `gleamLibrary`

```nix
pkgs.stdenv.mkDerivation (finalAttrs: {
  pname = "gleam-pkg";
  version = "1.0.0";
  src = ./.;

  gleamDeps = pkgs.gleamFetchDeps {
    inherit (finalAttrs) pname version src;
    hash = "...";
  };

  nativeBuildInputs = with pkgs; [
    gleamErlangHook
  ];
});
```

### mkGleamBurrito

Wraps a [gleam](https://gleam.run/) project into a single self-contained executable with [burrito](https://github.com/burrito-elixir/burrito). `src` can be a source directory or a gleam package built with `gleamFetchDeps` & `gleamErlangHook`. `target` (`linux`, `macos` or `windows`) and `targetCpu` (`x86_64` or `aarch64`) default to the host system.

```nix
pkgs.mkGleamBurrito {
  src = self.packages.${system}.default;
};
```

### getForgejoFlake

Fetches a flake from a [Forgejo](https://forgejo.org/) instance by `url`, `rev` and `hash`

```nix
(pkgs.getForgejoFlake {
  url = "https://trev.zip/llc/bumper";
  rev = "...";
  hash = "sha256-...";
}).packages.${system}.default
```

## Overlays

- [packages](#packages)
- [images](#images)
- [libs](#libs)

```nix
import nixpkgs {
  overlays = [
    trev.overlays.packages
    trev.overlays.images
    trev.overlays.libs
  ];
}
```

Python packages are added to every python package set (e.g. `pkgs.python3Packages.modal`), BEAM packages to `pkgs.beamPackages` and images to `pkgs.image`.

### static-pie

Makes gcc link static executables (e.g. `pkgsStatic`) as static PIE for ASLR, until [NixOS/nixpkgs#515233](https://github.com/NixOS/nixpkgs/pull/515233) lands. This rebuilds the static gcc, so static packages are no longer cached by cache.nixos.org. On musl, static PIE executables don't export symbols (`-Wl,--export-dynamic`), as musl can't relocate exported thread-local variables. 32-bit ARM, MIPS, SPARC and m68k are left as plain static executables, as gcc's link spec for them doesn't support static PIE.

```nix
import nixpkgs {
  overlays = [ trev.overlays.static-pie ];
}
```

### mingw

Makes nixpkgs' `abseil-cpp` and `protobuf` build for `x86_64-w64-mingw32` and `aarch64-w64-mingw32`. They're static libraries there, as their DLLs have problems of their own. Other platforms are left as they are.

```nix
import nixpkgs {
  overlays = [ trev.overlays.mingw ];
}
```

### trev

An overlay that adds all of the overlays but with the prefix `trev` (e.g. `pkgs.trev.bumper`). Also available as `trev.overlays.default`. Packages with a `-latest` suffix are also available without it (e.g. `pkgs.trev.go` for `go-latest`), as they can't replace nixpkgs' versions under `trev`.

```nix
import nixpkgs {
  overlays = [ trev.overlays.trev ];
}
```

## NixOS Modules

### Overlay

Adds the [trev](#trev) overlay to the nixosSystem's `pkgs`

```nix
nixosConfigurations = {
  laptop = nixpkgs.lib.nixosSystem {
    modules = [
      trev.nixosModules.overlay
      ({ pkgs, ... }: {
        environment.systemPackages = with pkgs; [
          trev.bumper
        ];
      })
    ];
  };
};
```

## Examples

### Development flake

A flake for developing rust projects

```nix
{
  nixConfig = {
    extra-substituters = [
      "https://nix.trev.zip"
    ];
    extra-trusted-public-keys = [
      "trev:I39N/EsnHkvfmsbx8RUW+ia5dOzojTQNCTzKYij1chU="
    ];
  };

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixpkgs-unstable";
    trevpkgs = {
      url = "github:spotdemo4/trevpkgs";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      trevpkgs,
      ...
    }:
    trevpkgs.libs.mkFlake (
      system: pkgs: {

        # nix develop [#...]
        devShells = {
          default = pkgs.mkShell {
            shellHook = pkgs.shellhook.ref;
            packages = with pkgs; [
              rustc
              cargo
            ];
          };
        };

        # nix run [#...]
        apps = pkgs.mkApps {
          default = "cargo run";
          test = "cargo test";
        };

        # nix build [#...]
        packages = {
          default = pkgs.rustPlatform.buildRustPackage (
            final: with pkgs.lib; {
              pname = "rust-template";
              version = "0.4.8";

              src = fileset.toSource {
                root = ./.;
                fileset = fileset.unions [
                  ./Cargo.lock
                  ./Cargo.toml
                  (fileset.fileFilter (file: file.hasExt "rs") ./.)
                ];
              };
              cargoLock.lockFile = ./Cargo.lock;
            }
          );
        };

        # nix build #images.[...]
        images = {
          default = pkgs.mkImage {
            src = self.packages.${system}.default;
          };
        };

        # nix flake check
        checks = pkgs.mkChecks {
          rust = {
            src = self.packages.${system}.default;
            packages = with pkgs; [
              rustfmt
              clippy
            ];
            script = ''
              cargo test --offline
              cargo fmt --check
              cargo clippy --offline -- -D warnings
            '';
          };

          tombi = {
            root = ./.;
            filter = file: file.hasExt "toml";
            packages = with pkgs; [
              tombi
            ];
            forEach = ''
              tombi format --offline --check "$file"
              tombi lint --offline --error-on-warnings "$file"
            '';
          };
        };
      }
    );
}
```

Templates for various languages can be found at [spotdemo4/templates](https://github.com/spotdemo4/templates)

### NixOS flake

A flake for NixOS utilizing the [Nix User Repository](https://github.com/nix-community/NUR)

```nix
{
  nixConfig = {
    extra-substituters = [
      "https://nix.trev.zip"
    ];
    extra-trusted-public-keys = [
      "trev:I39N/EsnHkvfmsbx8RUW+ia5dOzojTQNCTzKYij1chU="
    ];
  };

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    nur = {
      url = "github:nix-community/NUR";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, nur }: {
    nixosConfigurations = {
      laptop = nixpkgs.lib.nixosSystem {
        modules = [
          nur.modules.nixos.default # Add the NUR overlay

          ({ pkgs, ... }: {
            environment.systemPackages = [pkgs.nur.repos.trev.bumper]; # Use the NUR overlay
          })
        ];
      };
    };
  };
}
```

## Cache

Every package in this repo is built and cached each update. To pull from the cache instead of building:

### Single flake

```nix
{
  nixConfig = {
    extra-substituters = [
      "https://nix.trev.zip"
    ];
    extra-trusted-public-keys = [
      "trev:I39N/EsnHkvfmsbx8RUW+ia5dOzojTQNCTzKYij1chU="
    ];
  };
}
```

### Entire NixOS system

```nix
{
  nix.settings = {
    extra-substituters = [
      "https://nix.trev.zip"
    ];
    extra-trusted-public-keys = [
      "trev:I39N/EsnHkvfmsbx8RUW+ia5dOzojTQNCTzKYij1chU="
    ];
  };
}
```

## Contributing

see [CONTRIBUTING.md](CONTRIBUTING.md) for requirements and getting started
