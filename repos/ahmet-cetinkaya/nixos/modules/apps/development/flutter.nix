{
  pkgs,
  ...
}: let
  androidSdk = pkgs.androidenv.composeAndroidPackages { # Match the Android API/build-tool levels used by current Flutter projects.
    platformVersions = [
      "34"
      "35"
      "36"
    ];
    abiVersions = ["x86_64"]; # The emulator cannot run ARM images on this x86_64 host.
    buildToolsVersions = [
      "34.0.0"
      "35.0.0"
      "36.0.0"
    ];
    includeEmulator = true; # Keep local emulator development available without a separate SDK install.
    includeSources = false;
    includeSystemImages = true;
    includeNDK = false;
    includeExtras = [
      "extras;google;m2repository"
      "extras;android;m2repository"
    ];
  };

  # Helper script to fix Android SDK structure for Flutter
  # Flutter expects cmdline-tools/latest/bin/sdkmanager
  # Nix provides cmdline-tools/bin/sdkmanager
  fixFlutterAndroid = pkgs.writeShellScriptBin "fix-flutter-android" ''
    set -eu
    NIX_SDK="${androidSdk.androidsdk}/libexec/android-sdk"
    SDK_ROOT=$HOME/Android/Sdk
    mkdir -p "$SDK_ROOT"

    ensure_managed_sdk_link() {
      source="$1"
      destination="$2"

      if [ -e "$destination" ] && [ ! -L "$destination" ]; then
        echo "Refusing to replace non-symlink Android SDK component: $destination" >&2
        return 1
      fi

      ln -sfn "$source" "$destination"
    }

    # Symlink Nix-managed SDK components to a local folder.
    for dir in platforms platform-tools build-tools emulator system-images; do
      if [ -d "$NIX_SDK/$dir" ]; then
        ensure_managed_sdk_link "$NIX_SDK/$dir" "$SDK_ROOT/$dir"
      fi
    done

    # Fix cmdline-tools structure. The marker identifies the directory as
    # managed by this script and prevents replacing a user-managed SDK.
    # Flutter probes cmdline-tools/latest/bin/sdkmanager.
    # We provide a local wrapper that always uses --sdk_root=$SDK_ROOT.
    if [ -e "$SDK_ROOT/cmdline-tools" ] && [ ! -f "$SDK_ROOT/cmdline-tools/.nix-flutter-managed" ]; then
      echo "Refusing to replace user-managed Android SDK component: $SDK_ROOT/cmdline-tools" >&2
      exit 1
    fi
    mkdir -p "$SDK_ROOT/cmdline-tools"
    touch "$SDK_ROOT/cmdline-tools/.nix-flutter-managed"
    VERSIONED_DIR=$(ls -1 "$NIX_SDK/cmdline-tools" | head -n 1)
    if [ -n "$VERSIONED_DIR" ]; then
      ln -sfn "$NIX_SDK/cmdline-tools/$VERSIONED_DIR" "$SDK_ROOT/cmdline-tools/$VERSIONED_DIR"
      mkdir -p "$SDK_ROOT/cmdline-tools/latest/bin"
      for tool in sdkmanager avdmanager; do
        printf '#!/usr/bin/env sh\nexec "%s" --sdk_root="%s" "$@"\n' \
          "$NIX_SDK/cmdline-tools/$VERSIONED_DIR/bin/$tool" "$SDK_ROOT" >"$SDK_ROOT/cmdline-tools/latest/bin/$tool"
        chmod +x "$SDK_ROOT/cmdline-tools/latest/bin/$tool"
      done
      echo "Linked cmdline-tools version $VERSIONED_DIR"
    fi

    # Keep every license hash the user or sdkmanager already accepted: copy only
    # missing license files from the Nix SDK, then add the expected hashes that
    # are still absent, so Nix SDK refreshes do not re-prompt.
    mkdir -p "$SDK_ROOT/licenses"
    if [ -d "$NIX_SDK/licenses" ]; then
      for license in "$NIX_SDK"/licenses/*; do
        [ -e "$SDK_ROOT/licenses/$(basename "$license")" ] || cp -L "$license" "$SDK_ROOT/licenses/"
      done
    fi
    chmod -R u+w "$SDK_ROOT/licenses"

    add_license_hash() {
      file="$SDK_ROOT/licenses/$1"
      # License files often end without a newline; end every file with one so
      # each hash, ours or one appended later, stays on its own line.
      if [ -s "$file" ] && [ -n "$(tail -c1 "$file")" ]; then
        echo >>"$file"
      fi
      grep -qxF "$2" "$file" 2>/dev/null || printf '%s\n' "$2" >>"$file"
    }
    add_license_hash android-sdk-license 24333f8a63b6825ea9c5514f83c2829b004d1fee
    add_license_hash android-sdk-preview-license 84831b9409646a918e30573bab4c9c91346d8abd
    add_license_hash android-googletv-license 601085b94cd77f0b54ff86406957099ebe79c4d6
    add_license_hash android-googlexr-license ceff83576aac4f7f37cb98fe189e9fb3c49d3b81
    add_license_hash android-sdk-arm-dbt-license 859f317696f67ef3d7f30a50a5560e7834b43903
    add_license_hash google-gdk-license 33b6a2b64607f11b759f320ef9dff4ae5c47d97a
    add_license_hash mips-android-sysimage-license e9acab5b5fbb560a72cfaecce8946896ff6aab9d

    echo "Android SDK structure fixed in $SDK_ROOT"
  '';

in {
  environment = {
    systemPackages = with pkgs; [
      # Flutter & Android
      dart
      fvm
      androidSdk.androidsdk
      fixFlutterAndroid
      ktlint

      # Linux Development
      gtk3
      gtk3.dev
      glib
      glib.dev
      pango
      pango.dev
      cairo
      cairo.dev
      gdk-pixbuf
      gdk-pixbuf.dev
      atk
      atk.dev
      at-spi2-atk
      at-spi2-atk.dev
      harfbuzz
      harfbuzz.dev
      libsecret
      libsecret.dev
      libwebp
      jsoncpp
      pkg-config

      # Graphics
      libglvnd
      mesa
      mesa-demos
      egl-wayland
    ];
    variables = {
      ANDROID_HOME = "$HOME/Android/Sdk";
      ANDROID_SDK_ROOT = "$HOME/Android/Sdk";
    };
    sessionVariables = {
      # Updated ANDROID_HOME to point to our structured local folder
      ANDROID_HOME = "$HOME/Android/Sdk";
      ANDROID_SDK_ROOT = "$HOME/Android/Sdk";
      JAVA_HOME = "${pkgs.jdk17}/lib/openjdk";
    };
  };

  nixpkgs.config.android_sdk.accept_license = true;

  # Activation Scripts
  # Keep Flutter SDK layout and Android licenses synced after each system switch.
  # Runs as user "ac" so files in $HOME/Android/Sdk keep correct ownership.
  system.activationScripts.fixFlutterAndroid = {
    deps = ["users"];
    text = ''
      if [ -d /home/ac ]; then
        echo "Running fix-flutter-android for user ac..."
        ${pkgs.util-linux}/bin/runuser -u ac -- \
          ${pkgs.coreutils}/bin/env HOME=/home/ac USER=ac \
          ${fixFlutterAndroid}/bin/fix-flutter-android ||
          echo "warning: fix-flutter-android failed; run it as ac to see why" >&2
      fi
    '';
  };

}
