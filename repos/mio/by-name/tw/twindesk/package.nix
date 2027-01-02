{
  pkgs,
  fetchFromGitHub,
  nix-update,
  writeShellApplication,
}:
let
  version = "4.0.0";
  src = fetchFromGitHub {
    owner = "InukaAsith";
    repo = "TwinDesk";
    tag = "v${version}";
    hash = "sha256-lcElDBcsd2/cSueh3iE9kZ9FDd/o7rRU9fc614K5FF0=";
  };

  # The Linux app's only npm runtime dependency (shared/obs.js).
  wsSource = pkgs.fetchurl {
    url = "https://registry.npmjs.org/ws/-/ws-8.23.0.tgz";
    hash = "sha256-uL0QWidK6coRT4xs5NnbsMdk/lEYumM8VX4XA+KXxYc=";
  };

  updateScript = writeShellApplication {
    name = "update-twindesk";
    runtimeInputs = [
      nix-update
      pkgs.coreutils
      pkgs.gnused
      pkgs.jq
      pkgs.git
      pkgs.nix
    ];
    text = ''
      ${pkgs.lib.getExe nix-update} --flake --src-only \
        --version-regex '^v([0-9]+[.][0-9]+[.][0-9]+)$' \
        --override-filename by-name/tw/twindesk/package.nix twindesk "$@"

      repo=$(git rev-parse --show-toplevel)
      pkg="$repo/by-name/tw/twindesk/package.nix"
      cd "$repo"

      # Keep the ws tarball pin in step with linux/package-lock.json.
      # shellcheck disable=SC2016
      src_out=$(nix build --impure --no-link --print-out-paths --expr '
        let
          flake = builtins.getFlake (toString ./.);
          pkgs = import flake.inputs.nixpkgs.outPath { };
        in
        flake.legacyPackages.''${builtins.currentSystem}.twindesk.src
      ')
      ws_url=$(jq -r '.packages["node_modules/ws"].resolved' "$src_out/linux/package-lock.json")
      if [ -n "$ws_url" ] && [ "$ws_url" != "null" ]; then
        if ! grep -qF "url = \"$ws_url\";" "$pkg"; then
          ws_hash=$(nix hash convert --to sri --hash-algo sha256 "$(nix-prefetch-url "$ws_url")")
          sed -i '/  wsSource = pkgs.fetchurl {/,/  };/ s|^    url = .*|    url = "'"$ws_url"'";|' "$pkg"
          sed -i '/  wsSource = pkgs.fetchurl {/,/  };/ s|^    hash = .*|    hash = "'"$ws_hash"'";|' "$pkg"
        fi
      fi

      # nix-update does not know about the macOS npm dependency lock, so
      # refresh its npmDeps hash after the source bump.
      # shellcheck disable=SC2016
      build_log=$(nix build --impure --no-link --expr '
        let
          flake = builtins.getFlake (toString ./.);
          pkgs = import flake.inputs.nixpkgs.outPath { };
          src = flake.legacyPackages.''${builtins.currentSystem}.twindesk.src;
        in
        pkgs.fetchNpmDeps {
          inherit src;
          postPatch = "cp mac/package-lock.json package-lock.json";
          hash = pkgs.lib.fakeHash;
        }
      ' 2>&1 || true)
      npm_hash=$(printf '%s\n' "$build_log" | sed -nE 's/^ *got: *(sha256-[^ ]+)$/\1/p' | head -n 1)
      if [ -z "$npm_hash" ]; then
        echo "twindesk: could not determine the npm dependency hash; set npmDeps hash by hand" >&2
        exit 1
      fi
      sed -i '/  npmDeps = pkgs.fetchNpmDeps {/,/  };/ s|^      hash = "sha256-.*";|      hash = "'"$npm_hash"'";|' "$pkg"
    '';
  };

  meta = with pkgs.lib; {
    description = "All your computers and your phone, working as one desk";
    homepage = "https://github.com/InukaAsith/TwinDesk";
    license = licenses.gpl3Only;
    platforms = platforms.darwin ++ platforms.linux;
    mainProgram = "twindesk";
  };
in
if pkgs.stdenv.hostPlatform.isDarwin then
  let
    arch = if pkgs.stdenv.hostPlatform.isAarch64 then "arm64" else "x64";
    electron = pkgs.electron_44;
    # The macOS SDK in nixpkgs cannot run without the host's codesign.
    codesignWrapper = writeShellApplication {
      name = "codesign";
      text = ''exec /usr/bin/codesign "$@"'';
    };
  in
  pkgs.stdenv.mkDerivation {
    pname = "twindesk";
    inherit version src meta;

    patches = [ ./remove-update-checker.patch ];

    # Upstream's mac/build-app.sh signs the bundle with the host codesign.
    __noChroot = true;
    dontFixup = true;

    npmDeps = pkgs.fetchNpmDeps {
      inherit src;
      postPatch = "cp mac/package-lock.json package-lock.json";
      hash = "sha256-ZVhFkchWE9S/+TThalIXJVm3X3eHQ+Ic5UNCt0EkzJo=";
    };

    nativeBuildInputs = [
      pkgs.nodejs_22
      pkgs.npmHooks.npmConfigHook
      pkgs.swift
      pkgs.clang
      pkgs.rsync
      pkgs.coreutils
      pkgs.android-tools
      pkgs.unzip
      codesignWrapper
    ];

    buildInputs = [
      pkgs.apple-sdk_14
      pkgs.sqlite.dev
    ];

    env = {
      ELECTRON_SKIP_BINARY_DOWNLOAD = "1";
      ELECTRON_VERSION = electron.version;
      CPATH = "${pkgs.sqlite.dev}/include";
      C_INCLUDE_PATH = "${pkgs.sqlite.dev}/include";
      CPLUS_INCLUDE_PATH = "${pkgs.sqlite.dev}/include";
      SQLITE_INCLUDE = "${pkgs.sqlite.dev}/include";
    };

    postPatch = ''
      # npmConfigHook installs at the source root, but the app lives in mac/.
      cp mac/package.json mac/package-lock.json .

      # The SDK in nixpkgs has no sqlite3 module map, which the Swift helper needs.
      REAL_SDK=$(readlink -f ${pkgs.apple-sdk_14}/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk)
      COMBINED_SDK="$PWD/combined-sdk"
      cp -rs "$REAL_SDK" "$COMBINED_SDK"
      chmod -R u+w "$COMBINED_SDK/usr/include"
      cat > "$COMBINED_SDK/usr/include/SQLite3.modulemap" <<'EOF'
      module SQLite3 [system] {
        header "sqlite3.h"
        export *
      }
      EOF
      ln -sf ${pkgs.sqlite.dev}/include/sqlite3.h "$COMBINED_SDK/usr/include/sqlite3.h"
      ln -sf ${pkgs.sqlite.dev}/include/sqlite3ext.h "$COMBINED_SDK/usr/include/sqlite3ext.h"

      # build-app.sh fetches adb and Electron over the network; give it both.
      mkdir -p mac/vendor/adb "$PWD/electron-zip"
      cp ${pkgs.android-tools}/bin/adb mac/vendor/adb/adb
      chmod +x mac/vendor/adb/adb
      ln -s ${electron.src} "$PWD/electron-zip/electron-v${electron.version}-darwin-${arch}.zip"

      # Take the Electron version and the local zip from the build, not from npm.
      grep -q '^EV=' mac/build-app.sh
      sed -i 's|^EV=.*|EV="''${ELECTRON_VERSION}"|' mac/build-app.sh
      sed -i 's#--no-prune --asar=false#--electron-zip-dir="$ELECTRON_ZIP_DIR" --no-prune --asar=false#' mac/build-app.sh
      grep -q 'electron-zip-dir=' mac/build-app.sh
    '';

    buildPhase = ''
      runHook preBuild
      export SDKROOT="$PWD/combined-sdk"
      export ELECTRON_ZIP_DIR="$PWD/electron-zip"
      ln -sfn ../node_modules mac/node_modules
      cd mac
      ./build-app.sh ${arch}
      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      mkdir -p $out/Applications
      cp -R dist/TwinDesk.app $out/Applications/
      runHook postInstall
    '';

    passthru.updateScript = updateScript;
  }
else
  let
    inherit (pkgs) lib;
    nodeArch = if pkgs.stdenv.hostPlatform.isAarch64 then "arm64" else "x64";
    pythonEnv = pkgs.python3.withPackages (ps: [
      ps.pygobject3
      ps.gst-python
    ]);

    # The three Rust static libraries the helpers and the app link.
    tdfast = pkgs.rustPlatform.buildRustPackage {
      pname = "twindesk-tdfast";
      version = "0.1.0";
      inherit src;
      sourceRoot = "source/core/tdfast";
      cargoLock.lockFile = "${src}/core/tdfast/Cargo.lock";
      buildPhase = ''
        runHook preBuild
        cargo build --release --lib --offline
        runHook postBuild
      '';
      installPhase = ''
        runHook preInstall
        mkdir -p $out/lib
        cp target/release/libtdfast.a $out/lib/
        runHook postInstall
      '';
      doCheck = false;
    };

    tdstream = pkgs.rustPlatform.buildRustPackage {
      pname = "twindesk-tdstream";
      version = "0.1.0";
      inherit src;
      sourceRoot = "source/core/tdstream";
      cargoLock.lockFile = "${src}/core/tdstream/Cargo.lock";
      buildPhase = ''
        runHook preBuild
        cargo build --release --lib --offline
        runHook postBuild
      '';
      installPhase = ''
        runHook preInstall
        mkdir -p $out/lib
        cp target/release/libtdstream.a $out/lib/
        runHook postInstall
      '';
      doCheck = false;
    };

    tdvoice = pkgs.rustPlatform.buildRustPackage {
      pname = "twindesk-tdvoice";
      version = "0.1.0";
      inherit src;
      sourceRoot = "source/core";
      cargoRoot = "tdvoice";
      cargoLock.lockFile = "${src}/core/tdvoice/Cargo.lock";
      buildPhase = ''
        runHook preBuild
        cargo build --release --lib --offline --manifest-path tdvoice/Cargo.toml
        runHook postBuild
      '';
      installPhase = ''
        runHook preInstall
        mkdir -p $out/lib
        cp tdvoice/target/release/libtdvoice.a $out/lib/
        runHook postInstall
      '';
      doCheck = false;
    };

    iosSigner = pkgs.rustPlatform.buildRustPackage {
      pname = "twindesk-ios-signer";
      version = "3.0.0";
      inherit src;
      sourceRoot = "source/ios-signer";
      cargoLock.lockFile = "${src}/ios-signer/Cargo.lock";
      buildFeatures = [ "any-ipa" ];
      doCheck = false;
    };

    iosControl = pkgs.rustPlatform.buildRustPackage {
      pname = "twindesk-ios-control";
      version = "3.0.0";
      inherit src;
      sourceRoot = "source/ios-control";
      cargoLock = {
        lockFile = "${src}/ios-control/Cargo.lock";
        outputHashes = {
          "idevice-0.1.68" = "sha256-LyDDEDLd5UZprBnIiAH08thB5yGMSljm1W6o1xSyhUI=";
        };
      };
      doCheck = false;
    };

    runtimeDeps = with pkgs; [
      openssl
      dbus
      glib
      pulseaudio
      xdg-utils
      networkmanager
      android-tools
      xrandr
      libnotify
      playerctl
      wl-clipboard
      bluez
      openssh
      iproute2
      iw
      systemd
      glib.bin
      brightnessctl
      util-linux
      unzip
      p7zip
      polkit
      pythonEnv
    ];

    buildInputs = with pkgs; [
      # Native shell and pages (GTK 3 + WebKitGTK 4.1).
      gtk3
      webkitgtk_4_1
      libayatana-appindicator
      libsecret
      libxscrnsaver
      libx11
      libxext
      libxdamage
      libxfixes
      libxcomposite
      libxi
      libxtst
      libxrandr

      # Helpers (X11 input, BLE, Flick layer shell).
      glib
      gtk-layer-shell

      # tdscreen / tdsound.
      ffmpeg_7
      SDL2
      pango
      pipewire
      wayland
      openssl
      opus
      libpulseaudio
      libva
      libdrm

      # Engine.
      libpng
      libxcb
    ];
  in
  pkgs.stdenv.mkDerivation (finalAttrs: {
    pname = "twindesk";
    inherit version src meta;

    patches = [ ./remove-update-checker.patch ];

    nativeBuildInputs = with pkgs; [
      pkg-config
      makeWrapper
      nodejs
    ];

    inherit buildInputs;

    postPatch = ''
      # Flick opens gtk-layer-shell by name; ensure the Nix store path is used.
      substituteInPlace linux-helper/build.sh \
        --replace-fail "flick/flick.c src/json.c" "flick/flick.c src/json.c '-DLAYER_LIB=\"${pkgs.gtk-layer-shell}/lib/libgtk-layer-shell.so.0\"'"
    '';

    buildPhase = ''
      runHook preBuild

      # Use the prebuilt Rust libraries instead of cargo in the upstream scripts.
      mkdir -p core/tdfast/target/release core/tdstream/target/release core/tdvoice/target/release
      cp ${tdfast}/lib/libtdfast.a core/tdfast/target/release/
      cp ${tdstream}/lib/libtdstream.a core/tdstream/target/release/
      cp ${tdvoice}/lib/libtdvoice.a core/tdvoice/target/release/

      mkdir -p fake-cargo
      printf '#!/bin/sh\nexit 0\n' > fake-cargo/cargo
      chmod +x fake-cargo/cargo
      export PATH="$PWD/fake-cargo:$PATH"

      export CXXFLAGS="''${CXXFLAGS:-} -include stddef.h -include stdint.h"

      sh core/screen/build-linux.sh
      sh core/shell/build-linux.sh
      sh core/engine/build-linux.sh
      sh linux-helper/build.sh

      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall

      local share="$out/share/twindesk"
      mkdir -p "$out/bin" "$out/libexec/twindesk/resources" \
        "$out/share/applications" "$out/share/icons/hicolor/512x512/apps" \
        "$out/share/polkit-1/actions"
      mkdir -p "$share/linux" "$share/shared" "$share/node_modules/ws"

      # Linux app sources (the same exclusions as linux/installer/build.js).
      cp -r linux/. "$share/linux/"
      rm -rf "$share/linux/node_modules" "$share/linux/dist" "$share/linux/installer" \
        "$share/linux/package-lock.json" "$share/linux/kde" "$share/linux/fullkvm"
      find "$share/linux" -type d -name test -prune -exec rm -rf {} +

      # Shared modules and assets, without tests.
      for d in lang gi web airplay; do
        if [ -d "shared/$d" ]; then cp -r "shared/$d" "$share/shared/"; fi
      done
      find shared -maxdepth 1 -type f \
        \( -name '*.js' -o -name '*.css' -o -name '*.html' -o -name '*.webp' \) \
        -exec cp {} "$share/shared/" \;

      # TwinDesk Web and the phone app's web viewer.
      cp -r web "$share/web"
      rm -rf "$share/web/shortcuts-src"
      cp -r android/app/src/main/assets/web "$share/android-web"

      # Engine resources and binaries.
      mkdir -p "$share/core/shell" "$share/core/engine" "$share/core/screen/out"
      cp -r core/shell/page "$share/core/shell/page"
      cp core/engine/page-state.json "$share/core/engine/page-state.json"
      cp core/screen/out/tdscreen core/screen/out/tdsound "$share/core/screen/out/"

      # Linux helpers.
      mkdir -p "$share/linux-helper"
      cp -r linux-helper/bin "$share/linux-helper/bin"

      # iOS helpers.
      mkdir -p "$share/ios-signer/bin/${nodeArch}" "$share/ios-control/bin/${nodeArch}"
      cp ${iosSigner}/bin/twindesk-ios-signer "$share/ios-signer/bin/${nodeArch}/"
      cp ${iosControl}/bin/twindesk-ios-control "$share/ios-control/bin/${nodeArch}/"

      # Phone vendor files.
      mkdir -p "$share/linux/vendor"
      cp mac/vendor/scrcpy-server mac/vendor/twindesk-callsound.jar \
        mac/vendor/twindesk-relay.jar "$share/linux/vendor/"

      # The ws Node module.
      tar -xzf ${wsSource} -C "$share/node_modules/ws" --strip-components=1

      # Root metadata files.
      cp LICENSE THIRD_PARTY_NOTICES README.md "$share/"
      cp -r licenses "$share/licenses"
      echo -n "${version}" > "$share/release"

      cat > "$share/package.json" <<EOF
      {
        "name": "twindesk",
        "productName": "TwinDesk",
        "version": "${version}",
        "description": "TwinDesk for Linux",
        "license": "GPL-3.0",
        "homepage": "https://github.com/InukaAsith/TwinDesk",
        "main": "linux/main.js",
        "dependencies": { "ws": "*" }
      }
      EOF

      # Join the page scripts as the release package does.
      node tools/join-scripts.js "$share" linux/app.html linux/mesh/app.html

      install -m755 core/shell/out/twindesk-shell "$out/libexec/twindesk/twindesk"
      install -m755 core/shell/out/twindesk-shell-pages "$out/libexec/twindesk/twindesk-pages"
      install -m755 core/engine/out/twindesk-engine "$out/libexec/twindesk/twindesk-engine"
      ln -s ../../../share/twindesk "$out/libexec/twindesk/resources/app"

      # Extend helper and its polkit action.
      cat > "$out/libexec/twindesk-connector" <<'EOF'
      #!/bin/sh
      # TwinDesk: makes a spare display output count as connected while Extend is on, and gives it back
      # to the driver's detection after (the DRM connector's status). Run through pkexec: the polkit
      # action org.twindesk.linux.connector lets the person at the computer do it without a password.
      # Usage: twindesk-connector on|detect <connector, e.g. HDMI-A-2 or Virtual-2>
      case "$1" in on|detect) ;; *) echo "usage: twindesk-connector on|detect <connector>" >&2; exit 2 ;; esac
      case "$2" in ""|*[!A-Za-z0-9-]*) echo "bad connector name: $2" >&2; exit 2 ;; esac
      for f in /sys/class/drm/card[0-9]-"$2"/status /sys/class/drm/card[0-9][0-9]-"$2"/status; do
        [ -f "$f" ] && { echo "$1" > "$f"; exit; }
      done
      echo "no connector $2" >&2
      exit 1
      EOF
      chmod +x "$out/libexec/twindesk-connector"

      cat > "$out/share/polkit-1/actions/org.twindesk.linux.connector.policy" <<'EOF'
      <?xml version="1.0" encoding="UTF-8"?>
      <!DOCTYPE policyconfig PUBLIC "-//freedesktop//DTD PolicyKit Policy Configuration 1.0//EN"
       "http://www.freedesktop.org/standards/PolicyKit/1/policyconfig.dtd">
      <policyconfig>
        <vendor>TwinDesk</vendor>
        <vendor_url>https://github.com/InukaAsith/TwinDesk</vendor_url>
        <action id="org.twindesk.linux.connector">
          <description>Switch a spare display output on for TwinDesk's Extend</description>
          <message>TwinDesk wants to switch a spare display output on or off</message>
          <defaults>
            <allow_any>auth_admin</allow_any>
            <allow_inactive>auth_admin</allow_inactive>
            <allow_active>yes</allow_active>
          </defaults>
          <annotate key="org.freedesktop.policykit.exec.path">/run/current-system/sw/libexec/twindesk-connector</annotate>
        </action>
      </policyconfig>
      EOF

      # Desktop entry and icon.
      cp linux/assets/icon.png "$out/share/icons/hicolor/512x512/apps/twindesk.png"
      cat > "$out/share/applications/twindesk.desktop" <<'EOF'
      [Desktop Entry]
      Name=TwinDesk
      Comment=Share mouse, keyboard, clipboard, files and screens with your other computer
      Exec=twindesk %U
      Icon=twindesk
      Type=Application
      StartupWMClass=TwinDesk
      Categories=Utility;
      Keywords=KVM;mouse;keyboard;clipboard;screen;share;
      MimeType=x-scheme-handler/sms;x-scheme-handler/tel;
      EOF

      makeWrapper "$out/libexec/twindesk/twindesk" "$out/bin/twindesk" \
        --set TWINDESK_BIN "$out/bin/twindesk" \
        --set CHROME_DESKTOP "twindesk.desktop" \
        --prefix PATH : "${lib.makeBinPath runtimeDeps}" \
        --prefix GI_TYPELIB_PATH : "${
          lib.makeSearchPath "lib/girepository-1.0" [
            pkgs.glib
            pkgs.gobject-introspection
            pkgs.gst_all_1.gstreamer
            pkgs.gst_all_1.gst-plugins-base
          ]
        }" \
        --prefix GST_PLUGIN_SYSTEM_PATH_1_0 : "${
          lib.makeSearchPath "lib/gstreamer-1.0" [
            pkgs.gst_all_1.gstreamer
            pkgs.gst_all_1.gst-plugins-base
          ]
        }"

      runHook postInstall
    '';

    passthru.updateScript = updateScript;
  })
