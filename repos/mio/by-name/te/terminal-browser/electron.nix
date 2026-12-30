{
  lib,
  stdenv,
  nixpkgs_pkgs,
  makeWrapper,
  wrapGAppsHook3,
  glib,
  gtk3,
  gtk4,
  git,
  src,
}:

# Build terminal-browser's patched Electron runtime from source.
#
# The build reuses nixpkgs' electron-source packaging (same Chromium/Electron
# build system and pinned gclient dependencies) with terminal-browser's pinned
# Electron version and patch series.  The patch series lives in the pinned
# terminal-browser source tree, so it moves with the source revision.
#
# On Darwin, nixpkgs' Chromium packaging is Linux-only, so this package uses a
# vendored copy of it with Darwin support added (see ./chromium/common.nix).
let
  info = lib.importJSON ./electron-info.json;

  isDarwin = stdenv.hostPlatform.isDarwin;

  # CIPD chromium/gpu/angle-metal-shader-libraries (Chromium 156 DEPS
  # checkout_mac).  The system Metal toolchain is not in apple-sdk, so the
  # generated shader cache is staged like Chromium's own checkout would.
  angleMetalShaders = nixpkgs_pkgs.fetchzip {
    url = "https://chrome-infra-packages.appspot.com/dl/chromium/gpu/angle-metal-shader-libraries/+/S0FPOVKrgaiqyuR20SSHiPorLgYez29bfwEdKBobUMMC";
    extension = "zip";
    hash = "sha256-0HLYSAtB+/ACOT5rFzZfpBJef84HKejnXgF+3idQi7U=";
    stripRoot = false;
  };

  darwinDevtools = nixpkgs_pkgs.callPackage ./darwin-devtools.nix {
    apple-sdk = nixpkgs_pkgs.apple-sdk_27;
    bootstrap_cmds = nixpkgs_pkgs.darwin.bootstrap_cmds;
  };

  xcodeShims = nixpkgs_pkgs.callPackage ./xcode-shims.nix {
    apple-sdk = nixpkgs_pkgs.apple-sdk_27;
    developerDir = darwinDevtools;
    inherit (nixpkgs_pkgs) xcbuild ibtool;
  };

  # nixpkgs' electron/common.nix calls chromium.override { upstream-info; }
  # and then .mkDerivation.  On Darwin, provide the same interface backed by
  # the vendored Chromium packaging.
  darwinChromium = {
    override =
      { upstream-info, ... }:
      let
        chromiumVersionAtLeast = min-version: lib.versionAtLeast upstream-info.version min-version;
        versionRange =
          min-version: upto-version:
          lib.versionAtLeast upstream-info.version min-version
          && lib.versionOlder upstream-info.version upto-version;
      in
      {
        mkDerivation = nixpkgs_pkgs.callPackage ./mk-chromium.nix {
          inherit
            upstream-info
            chromiumVersionAtLeast
            versionRange
            ;
          pkgs = nixpkgs_pkgs;
          inherit (nixpkgs_pkgs) lib stdenv callPackage;
          apple-sdk = nixpkgs_pkgs.apple-sdk_27;
        };
      };
  };

  electronCommon =
    if isDarwin then
      nixpkgs_pkgs.callPackage ./electron-common.nix {
        inherit info;
        nixpkgsSrc = nixpkgs_pkgs.path;
        chromium = darwinChromium;
        libnotify = null;
        libpulseaudio = null;
        libsecret = null;
        pipewire = null;
        speechd-minimal = null;
      }
    else
      nixpkgs_pkgs.callPackage "${nixpkgs_pkgs.path}/pkgs/development/tools/electron/common.nix" {
        inherit info;
      };

  darwinPostPatch = ''
        # nix cc-wrapper rejects --target=*-apple-macos; Chromium emits that triple.
        substituteInPlace build/config/mac/BUILD.gn \
          --replace-fail '--target=$clang_arch-apple-macos' '--target=$clang_arch-apple-darwin'

        # Chromium's pkg-config.py returns empty results on non-Linux so Linux
        # unbundle shims (libxml/flac/...) get no -isystem/-l flags on Darwin.
        substituteInPlace build/config/linux/pkg-config.py \
          --replace-fail 'if "linux" not in sys.platform:' 'if "linux" not in sys.platform and "darwin" not in sys.platform:'

        # Keep nix store paths absolute when the SDK sysroot is set.
        python3 - <<'PY'
    from pathlib import Path
    p = Path("build/config/linux/pkg-config.py")
    text = p.read_text()
    old = "    if os.path.isabs(path) and not path.startswith(sysroot):"
    new = "    if path.startswith('/nix/'):\n        return path\n    if os.path.isabs(path) and not path.startswith(sysroot):"
    if old in text and "if path.startswith('/nix/')" not in text:
        p.write_text(text.replace(old, new, 1))
    PY

        # With -isysroot, Darwin clang remaps absolute -isystem/-L under the SDK.
        python3 - <<'PY'
    from pathlib import Path
    p = Path("build/config/linux/pkg_config.gni")
    text = p.read_text()
    old = "if (_pkg_config_requires_abs_path && (use_sysroot || use_remoteexec)) {"
    new = "if (_pkg_config_requires_abs_path) {"
    if old in text:
        text = text.replace(old, new, 1)
    old_libs = """    if (!defined(invoker.ignore_libs) || !invoker.ignore_libs) {
                libs = pkgresult[2]
                lib_dirs = pkgresult[3]
              }"""
    new_libs = """    if (!defined(invoker.ignore_libs) || !invoker.ignore_libs) {
                libs = pkgresult[2]
                lib_dirs = []
                foreach(_lib_dir, pkgresult[3]) {
                  if (_pkg_config_requires_abs_path) {
                    lib_dirs += [ rebase_path(_lib_dir, root_build_dir) ]
                  } else {
                    lib_dirs += [ _lib_dir ]
                  }
                }
              }"""
    if old_libs in text:
        text = text.replace(old_libs, new_libs, 1)
    p.write_text(text)
    PY

        # Match nixpkgs Darwin stdenv minos (14.0); Electron asserts 13.0.
        substituteInPlace electron/BUILD.gn \
          --replace-fail 'mac_deployment_target == "13.0"' 'mac_deployment_target == "14.0"'

        # macOS SDK compatibility fixes carried by the Darwin Chromium packaging.
        python3 - <<'PY'
    from pathlib import Path
    subs = [
        ("base/process/launch_mac.cc",
         "posix_spawn_file_actions_addchdir(",
         "posix_spawn_file_actions_addchdir_np("),
        ("skia/ext/skia_utils_mac.mm",
         "kCGImageByteOrder32Host",
         "kCGImageByteOrder32Little"),
        ("third_party/blink/renderer/platform/mac/graphics_context_canvas.mm",
         "kCGImageByteOrder32Host",
         "kCGImageByteOrder32Little"),
        ("net/base/apple/url_conversions.mm",
         "anyAppleOS 27.0",
         "macOS 14.0"),
        ("ui/display/mac/screen_utils_mac.mm",
         "screen.CGDirectDisplayID",
         '[[[screen deviceDescription] objectForKey:@"NSScreenNumber"] unsignedIntValue]'),
        ("components/remote_cocoa/app_shim/native_widget_ns_window_bridge.mm",
         "[NSGlassEffectView class]",
         'NSClassFromString(@"NSGlassEffectView")'),
    ]
    for name, old, new in subs:
        p = Path(name)
        if p.exists():
            text = p.read_text()
            if old in text:
                p.write_text(text.replace(old, new))
    PY

        mkdir -p ui/gl/resources/angle-metal
        cp -f ${angleMetalShaders}/gpu_shader_cache.bin ui/gl/resources/angle-metal/
  '';

  electronUnwrapped = (
    electronCommon.overrideAttrs (
      finalAttrs: prevAttrs:
      {
        nativeBuildInputs =
          (prevAttrs.nativeBuildInputs or [ ])
          ++ [
            git
            nixpkgs_pkgs.zip
          ]
          ++ lib.optionals isDarwin [
            xcodeShims
            darwinDevtools
            nixpkgs_pkgs.xcbuild
            nixpkgs_pkgs.darwin.bootstrap_cmds
          ]
          ++ [ makeWrapper ]
          ++ lib.optional stdenv.hostPlatform.isLinux wrapGAppsHook3;

        buildInputs =
          (prevAttrs.buildInputs or [ ])
          ++ lib.optionals stdenv.hostPlatform.isLinux [
            glib
            gtk3
            gtk4
          ];

        # Apply terminal-browser's patches to the Electron tree before
        # nixpkgs' electron patch loop runs.  That loop then applies the
        # Chromium patches added by this series as well.
        postPatch = ''
          for patch in ${src}/pixel/electron/patches/*.patch; do
            echo "applying $(basename "$patch")"
            git apply -p1 --directory=electron "$patch"
          done
        ''
        + "\n"
        + lib.optionalString isDarwin (darwinPostPatch + "\n")
        + (prevAttrs.postPatch or "");

        configurePhase =
          lib.optionalString isDarwin ''
            export PATH="${darwinDevtools}/bootstrap_cmds/bin:${darwinDevtools}/Toolchains/XcodeDefault.xctoolchain/usr/bin:${xcodeShims}/bin:$PATH"
          ''
          +
            lib.replaceStrings
              [ "--args=${lib.escapeShellArg prevAttrs.gnFlags}" ]
              [ "--args=${lib.escapeShellArg finalAttrs.gnFlags}" ]
              (prevAttrs.configurePhase or "");

        # electron 45.5.0's build/args/all.gn adds node_path and
        # produce_v8_compile_hints; nixpkgs' electron gnFlags mirrors all.gn
        # manually, so carry the new flags here.  Newer nixpkgs already sets
        # node_path, so only add it when it is missing.
        gnFlags =
          prevAttrs.gnFlags
          + lib.optionalString (
            !lib.hasInfix "node_path=" prevAttrs.gnFlags
          ) " node_path=\"//third_party/electron_node\""
          + " produce_v8_compile_hints=false";

        dontWrapGApps = true;

        # Match the upstream release layout: the Electron executable is named
        # pixel, and Darwin gets the pixel bundle identifiers and LSUIElement.
        postFixup =
          (prevAttrs.postFixup or "")
          + lib.optionalString stdenv.hostPlatform.isLinux ''
            mv $out/libexec/electron/electron $out/libexec/electron/pixel
            makeWrapper $out/libexec/electron/pixel $out/bin/electron "''${gappsWrapperArgs[@]}"
          ''
          + lib.optionalString stdenv.hostPlatform.isDarwin ''
            app=$out/libexec/electron/Electron.app
            mv "$app/Contents/MacOS/Electron" "$app/Contents/MacOS/pixel"
            /usr/libexec/PlistBuddy -c "Add :LSUIElement bool true" "$app/Contents/Info.plist" 2>/dev/null \
              || /usr/libexec/PlistBuddy -c "Set :LSUIElement true" "$app/Contents/Info.plist"
            /usr/libexec/PlistBuddy \
              -c "Set :CFBundleExecutable pixel" \
              -c "Set :CFBundleName pixel" \
              -c "Set :CFBundleDisplayName pixel" \
              -c "Set :CFBundleIdentifier dev.zenbu.pixel" \
              "$app/Contents/Info.plist"
            makeWrapper "$app/Contents/MacOS/pixel" $out/bin/electron
          '';

        passthru = (prevAttrs.passthru or { }) // {
          executable =
            if stdenv.hostPlatform.isDarwin then
              "${finalAttrs.finalPackage}/libexec/electron/Electron.app/Contents/MacOS/pixel"
            else
              "${finalAttrs.finalPackage}/libexec/electron/pixel";
          inherit info;
        };

        meta = (prevAttrs.meta or { }) // {
          description = "Patched Electron runtime for terminal-browser (built from source)";
          sourceProvenance = with lib.sourceTypes; [ fromSource ];
        };
      }
      // lib.optionalAttrs isDarwin {
        # Darwin's dtrace and PlistBuddy are host-only tools; the shims call
        # /usr/sbin/dtrace and /usr/libexec/PlistBuddy, which need the sandbox off.
        __noChroot = true;
      }
    )
  );
in
electronUnwrapped
