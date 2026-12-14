{
  lib,
  callPackage,
  fetchFromGitHub,
  fetchurl,
  flutter,
  nix,
  nix-prefetch-git,
  runCommand,
  yq-go,
  cacert,
  cocoapods,
  coreutils,
  diffutils,
  python3,
  sqlite,
  stdenv,
  writableTmpDirAsHomeHook,
  writeShellApplication,
  writeScript,
  _experimental-update-script-combinators,
  gitUpdater,
  dart,
  git,
  jq,
  pkg-config,
  cmake,
  ninja,
  clang,
  patchelf,
  gtk3,
  glib,
  libsecret,
  keybinder3,
  curl,
  xz,
  libpulseaudio,
  gobject-introspection,
  librsvg,
  libepoxy,
  libva,
  libvdpau,
  alsa-lib,
  lz4,
  libglvnd,
  libx11,
  libgbm,
  libdrm,
  mesa,
  jdk,
  wrapGAppsHook3,
  telegram-desktop,
  xvfb-run,
  labwc,
  dbus,
  gnome-keyring,
  apiId ? null,
  apiHash ? null,
}:

let
  # The shared builder adds macOS support around nixpkgs' Flutter build
  # machinery, which otherwise only implements Linux and web targets.
  buildFlutterApp = callPackage ../../nr/nrs-client/build-support/build-flutter-application.nix { };

  isDarwin = stdenv.hostPlatform.isDarwin;
  isLinux = stdenv.hostPlatform.isLinux;

  linuxLibs = [
    gtk3
    glib
    libsecret
    keybinder3
    curl
    xz
    libpulseaudio
    librsvg
    libepoxy
    libva
    libvdpau
    alsa-lib
    lz4
    libglvnd
    libx11
    libgbm
    libdrm
    mesa
    sqlite
  ];

  # Reuse the Telegram API credentials nixpkgs already passes to
  # telegram-desktop. Only plain strings are read from cmakeFlags, so
  # telegram-desktop stays out of the build and runtime closure.
  extractCmakeFeature =
    name:
    let
      values = lib.concatMap (
        flag:
        let
          match = builtins.match "-D${name}(:[A-Z]+)?=(.+)" flag;
        in
        lib.optional (match != null) (builtins.elemAt match 1)
      ) telegram-desktop.unwrapped.cmakeFlags;
    in
    assert lib.assertMsg (
      values != [ ]
    ) "mithka: could not find ${name} in telegram-desktop.unwrapped.cmakeFlags";
    builtins.head values;

  resolvedApiId =
    assert lib.assertMsg (
      (apiId == null) == (apiHash == null)
    ) "mithka: apiId and apiHash must either both be set or both be null";
    if apiId != null then toString apiId else extractCmakeFeature "TDESKTOP_API_ID";

  resolvedApiHash =
    assert lib.assertMsg (
      (apiId == null) == (apiHash == null)
    ) "mithka: apiId and apiHash must either both be set or both be null";
    if apiHash != null then apiHash else extractCmakeFeature "TDESKTOP_API_HASH";

  # Upstream's placeholders in lib/config/secrets_example.dart, rewritten with
  # the resolved credentials in postPatch.
  secretsApiIdPlaceholder = "static const int apiId = 0;";
  secretsApiHashPlaceholder = "static const String apiHash = '';";

  mdkArchiveName =
    if stdenv.hostPlatform.isAarch64 then "mdk-sdk-linux.tar.xz" else "mdk-sdk-linux-x64.tar.xz";

  mdkSha256 =
    if stdenv.hostPlatform.isAarch64 then
      "d89195411c42d213013f3e48f2ae707dffc6b750a73a56bdf7793dade582d6ae"
    else
      "0e0aee20b1c12cbc2e5b362ad028e556748a39ba9785a1065bed0dea1148a882";

  # The upstream GitHub mirror can lag behind MDK's key-free playback window.
  # Pin the verified nightly archive and let fvp validate its digest, API level,
  # supported Apple slices, and build stamp before linking it.
  mdkAppleSdkUrl = "https://sourceforge.net/projects/mdk-sdk/files/nightly/mdk-sdk-apple.tar.xz/download";
  mdkAppleSdkSha256 = "41caa38064a8c175e931b80ef5493273ef64f000db9ed68a7df3838020f52889";

  mdkArchive = fetchurl {
    url = "https://github.com/iebb/f-videoplayer/releases/download/mdk-nightly-2026-08-14/${mdkArchiveName}";
    hash = builtins.convertHash {
      hash = "sha256:${mdkSha256}";
      toHashFormat = "sri";
    };
  };

  updateMithka = writeShellApplication {
    name = "update-mithka";
    runtimeInputs = [
      coreutils
      diffutils
      nix
      nix-prefetch-git
      python3
    ];
    text = ''
      set -euo pipefail

      package_dir=by-name/mi/mithka
      system="$(nix eval --raw --impure --expr builtins.currentSystem)"
      generated="$(nix build --no-link --print-out-paths ".#legacyPackages.''${system}.mithka.pubspecSource")"

      if ! cmp -s "$generated" "$package_dir/pubspec.lock.json"; then
        cp "$generated" "$package_dir/pubspec.lock.json.tmp"
        mv "$package_dir/pubspec.lock.json.tmp" "$package_dir/pubspec.lock.json"
      fi

      python3 ${dart.fetchGitHashesScript} \
        --input "$package_dir/pubspec.lock.json" \
        --output "$package_dir/git-hashes.json"

      # The app manifest pins the TDLib revision and the Mithka patch set, so
      # tdjson.nix builds that source. Only the two tarball hashes in
      # package.nix depend on the app version; keep them in step with it.
      app_src="$(nix build --no-link --print-out-paths ".#legacyPackages.''${system}.mithka.src")"
      read -r tdlib_rev patches_rev < <(
        python3 -c '
      import json, sys
      pins = json.load(open(sys.argv[1]))
      print(pins["upstream_sha"], pins["mithka_tdjson_sha"])
      ' "$app_src/scripts/tdjson-manifest.json"
      )

      sri_hash() {
        nix hash convert --to sri --hash-algo sha256 \
          "$(nix-prefetch-url --unpack "$1" 2>/dev/null | tail -n 1)"
      }

      tdlib_hash="$(sri_hash "https://github.com/tdlib/td/archive/$tdlib_rev.tar.gz")"
      patches_hash="$(sri_hash "https://github.com/iebb/mithka-tdjson/archive/$patches_rev.tar.gz")"

      python3 - "$package_dir/package.nix" "$tdlib_hash" "$patches_hash" <<'PY'
      import re
      import sys

      path, tdlib_hash, patches_hash = sys.argv[1:4]
      text = open(path).read()
      for name, value in (("tdlibHash", tdlib_hash), ("patchesHash", patches_hash)):
          text, count = re.subn(
              r'^(\s*' + name + r' = ")sha256-[^"]*(";)$',
              lambda match: match.group(1) + value + match.group(2),
              text,
              flags=re.MULTILINE,
          )
          if count != 1:
              raise SystemExit(f"expected one {name} line in {path}, found {count}")
      open(path, "w").write(text)
      PY
    '';
  };

  # nixpkgs only ships prebuilt sqlcipher binaries for Linux. Mithka uses the
  # default SQLite implementation, so point both sqlite3.dart backends at the
  # Nixpkgs libraries instead of making a Darwin build depend on sqlcipher.
  sqlite3SourceBuilder =
    { version, src, ... }:
    stdenv.mkDerivation {
      pname = "sqlite3";
      inherit version src;
      inherit (src) passthru;

      setupHook = lib.optionalString isDarwin (
        writeScript "sqlite3-setup-hook" ''
          sqliteFixupHook() {
            runtimeDependencies+=('${lib.getLib sqlite}')
          }

          preFixupHooks+=(sqliteFixupHook)
        ''
      );

      postPatch = ''
        substituteInPlace lib/src/hook/compile/description.dart \
          --replace-fail "return fromGitHub(LibraryType.sqlite3);" "return LookupSystem('sqlite3');"

        substituteInPlace lib/src/hook/compile/description.dart \
          --replace-fail "return fromGitHub(LibraryType.sqlcipher);" "return LookupSystem('sqlcipher');"
      '';

      installPhase = ''
        runHook preInstall
        cp -R . "$out"
        runHook postInstall
      '';
    };

  # fvp comes from a path inside the pinned cineplay monorepo. nixpkgs'
  # prebuilt fvp builder assumes a standalone package on Linux, so select the
  # package subdirectory here and leave Darwin's SDK refresh to upstream.
  fvpSourceBuilder =
    { version, src, ... }:
    let
      packageRoot = src.passthru.packageRoot or ".";
    in
    stdenv.mkDerivation {
      pname = "fvp";
      inherit version;
      src = "${src}/${packageRoot}";

      nativeBuildInputs = lib.optionals isLinux [ xz ];

      passthru = (src.passthru or { }) // {
        packageRoot = ".";
      };

      installPhase = ''
        runHook preInstall
        cp -R . "$out"
      ''
      + lib.optionalString isLinux ''
        # fvp's CMake downloads this SDK at build time. Bake the verified
        # archive's contents and its expected digest into the source so the
        # sandboxed build takes the no-download path. The macro resolves
        # MDK_SDK_ROOT from linux/CMakeLists.txt, hence linux/ here.
        mkdir -p "$out/linux"
        tar -xf ${mdkArchive} -C "$out/linux"
        echo ${mdkSha256} > "$out/linux/mdk-sdk/.fvp-archive-sha256"
        cp ${mdkArchive} "$out/linux/${mdkArchiveName}"
      ''
      + ''
        runHook postInstall
      '';
    };
in
lib.overrideDerivation
  (buildFlutterApp (
    finalAttrs:
    let
      # The app's manifest pins the TDLib revision and the Mithka patch set,
      # so the library is built from that source here instead of being taken
      # from the release artifacts. Only the two tarball hashes need updating
      # when the app moves; updateMithka does that.
      tdjsonManifest = lib.importJSON (finalAttrs.src + "/scripts/tdjson-manifest.json");
      tdjson = callPackage ./tdjson.nix {
        version = tdjsonManifest.tdlib_version;
        tdlibRev = tdjsonManifest.upstream_sha;
        tdlibHash = "sha256-QLEKTD7JKczOOmFh93b31Wof929lWqFG+kvPGxZMt74=";
        patchesRev = tdjsonManifest.mithka_tdjson_sha;
        patchesHash = "sha256-sotyoplS0mt9sYptxXGH5J/NvdF3L5gAxr9RYSN6zg4=";
      };
    in
    {
      pname = "mithka";
      version = "1.14.4";

      src = fetchFromGitHub {
        owner = "iebb";
        repo = "mithka";
        tag = "v${finalAttrs.version}";
        hash = "sha256-0zOBR4Hx7k1EkOuGkxsmHI4WJeIGZcbD/3Xs7pQNrpg=";
      };

      patches = [
        ./linux-notifications.patch
        ./linux-wayland-csd.patch
        ./proxy-parameters.patch
        ./source-tdjson.patch
      ];

      pubspecLock =
        let
          lock = lib.importJSON ./pubspec.lock.json;
        in
        lock
        // {
          packages = {
            # Flutter 3.50's SDK depends on listen, while upstream's Dart
            # 3.12-era lockfile predates that dependency.
            listen = {
              dependency = "transitive";
              description = {
                name = "listen";
                sha256 = "sha256-R1AaCAFqQ/yteSUkOdcj9Q8U+I+nv9ihd+CkF+XJ4fI=";
                url = "https://pub.dev";
              };
              source = "hosted";
              version = "1.0.1";
            };
          }
          // lock.packages;
        };
      gitHashes = lib.importJSON ./git-hashes.json;
      customSourceBuilders.sqlite3 = sqlite3SourceBuilder;
      customSourceBuilders.fvp = fvpSourceBuilder;
      sdkSourceBuilders.flutter =
        name:
        runCommand "flutter-sdk-${name}"
          {
            passthru.packageRoot = ".";
          }
          ''
            for path in '${flutter}/packages/${name}' '${flutter}/bin/cache/pkg/${name}'; do
              if [ -d "$path" ]; then
              cp -RL "$path" "$out"
                chmod -R u+w "$out"
                exit 0
              fi
            done

            echo "The Flutter SDK does not contain the requested package: ${name}" >&2
            exit 1
          '';
      targetFlutterPlatform = if isDarwin then "macos" else "linux";

      dontUseCmakeConfigure = true;

      nativeBuildInputs = [
        cacert
        python3
        jq
      ]
      ++ lib.optionals isDarwin [
        cocoapods
        writableTmpDirAsHomeHook
      ]
      ++ lib.optionals isLinux [
        git
        pkg-config
        cmake
        ninja
        clang
        patchelf
        jdk
        wrapGAppsHook3
        gobject-introspection
      ];

      buildInputs = lib.optionals isLinux linuxLibs;

      postPatch = ''
        chmod -R u+w macos

        # Upstream only ships the placeholder secrets file. Bake in the API
        # credentials instead of making every user register their own
        # my.telegram.org pair; override them with the apiId/apiHash args.
        cp lib/config/secrets_example.dart lib/config/secrets.dart
        substituteInPlace lib/config/secrets.dart \
          --replace-fail ${lib.escapeShellArg secretsApiIdPlaceholder} \
            ${lib.escapeShellArg "static const int apiId = ${resolvedApiId};"} \
          --replace-fail ${lib.escapeShellArg secretsApiHashPlaceholder} \
            ${lib.escapeShellArg "static const String apiHash = '${resolvedApiHash}';"}
      ''
      + lib.optionalString isDarwin ''
        # Upstream's Xcode phase only embeds this file (see
        # source-tdjson.patch); it is our source build of the pinned revision.
        install -Dm755 ${tdjson}/lib/libtdjson.dylib native-libs/libtdjson.dylib
      ''
      + lib.optionalString isLinux ''
        mkdir -p native-libs
        cp ${tdjson}/lib/libtdjson.so native-libs/libtdjson.so
        chmod +x native-libs/libtdjson.so
      '';

      preBuild =
        lib.optionalString isDarwin ''
          source ${../../../shared/darwin-xcode-shim.sh}
          fakeXcodeSetup
        ''
        + ''
          export SSL_CERT_FILE="${cacert}/etc/ssl/certs/ca-bundle.crt"
          export GIT_SSL_CAINFO="$SSL_CERT_FILE"
          unset LD
        ''
        + lib.optionalString isDarwin ''
          flutter config --enable-swift-package-manager >/dev/null
        ''
        + ''
          # The git dependency is immutable in the Nix store, but upstream's MDK
          # freshness policy writes a newly verified SDK into its package. Repoint
          # package_config at a writable copy for that refresh and the build.
          fvp_root="$(
            jq --raw-output '
              .packages[]
              | select(.name == "fvp")
              | .rootUri
              | sub("file://"; "")
              | sub("/$"; "")
            ' .dart_tool/package_config.json
          )"
          cp -R "$fvp_root" fvp
          chmod -R u+w fvp
          jq --arg root "file://$PWD/fvp/." '
            .packages |= map(if .name == "fvp" then .rootUri = $root else . end)
          ' .dart_tool/package_config.json > .dart_tool/package_config.json.tmp
          mv .dart_tool/package_config.json.tmp .dart_tool/package_config.json
        ''
        + lib.optionalString isDarwin ''
          MDK_APPLE_SDK_SOURCE=url \
            MDK_APPLE_SDK_URL=${lib.escapeShellArg mdkAppleSdkUrl} \
            MDK_APPLE_SDK_SHA256=${mdkAppleSdkSha256} \
            MDK_FVP_ROOT="$PWD/fvp" sh scripts/refresh-apple-mdk.sh refresh
        ''
        + lib.optionalString isLinux ''
          export CC=clang
          export CXX=clang++

          # package:jni's CMake looks for the JNI headers and libjvm.
          export JAVA_HOME="${jdk.home}"

          # fvp's CMake fetches this archive from the network. Park the pinned
          # copy where deps.cmake looks (linux/, the macro's caller) so the
          # sandboxed build reuses it.
          cp ${mdkArchive} "fvp/linux/${mdkArchiveName}"
        '';

      postInstall = lib.optionalString isLinux ''
        install -m 0755 native-libs/libtdjson.so \
          "$out/app/${finalAttrs.pname}/lib/libtdjson.so"
      '';

      # Startup regression check. The local-notification plugin aborts launch
      # when its Linux settings are missing, so run the real entry point under
      # a virtual display and require it to reach TDLib's first state.
      doInstallCheck = isLinux;

      nativeInstallCheckInputs = lib.optionals isLinux [
        xvfb-run
        labwc
        dbus
        gnome-keyring
      ];

      installCheckPhase = lib.optionalString isLinux ''
        set -euo pipefail
        runHook preInstallCheck

        wrapper="$out/bin/${finalAttrs.pname}"
        grep -Fq -- "${lib.getLib gtk3}/lib" "$wrapper"
        grep -Fq -- "${lib.getLib sqlite}/lib" "$wrapper"
        grep -Fq -- "${lib.getLib libva}/lib" "$wrapper"
        grep -Fq -- "${lib.getLib libvdpau}/lib" "$wrapper"
        if grep -Fq -- "'\"${lib.getLib gtk3}/lib" "$wrapper" \
          || grep -Fq -- "${lib.getLib sqlite}/lib\"'" "$wrapper"; then
          echo "mithka wrapper has malformed quoted library paths" >&2
          exit 1
        fi

        flutter test --no-pub test/tdlib_bot_api/td_proxy_parameters_test.dart

        tmp_home="$(mktemp -d)"
        trap 'rm -rf "$tmp_home"' EXIT
        log="$tmp_home/startup.log"
        wayland_log="$tmp_home/wayland.log"

        # flutter_secure_storage aborts the process when the session has no
        # Secret Service, so the check runs its own bus and unlocked keyring.
        dbus-run-session --config-file=${dbus}/share/dbus-1/session.conf -- \
          xvfb-run -a bash -c '
          set -euo pipefail
          export HOME="$1"
          export XDG_DATA_HOME="$1/.local/share"
          export XDG_CONFIG_HOME="$1/.config"
          export XDG_RUNTIME_DIR="$1/run"
          mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_RUNTIME_DIR"
          chmod 700 "$XDG_RUNTIME_DIR"
          # The sandbox has no /etc/glvnd, and leaving it out makes Flutter
          # abort in EGL before the app code even starts.
          export __EGL_VENDOR_LIBRARY_FILENAMES="${mesa}/share/glvnd/egl_vendor.d/50_mesa.json"
          export LIBGL_ALWAYS_SOFTWARE=1
          printf "\n" | ${lib.getExe' gnome-keyring "gnome-keyring-daemon"} --unlock --components=secrets >/dev/null 2>&1
          "$2" >"$3" 2>&1 &
          pid=$!
          for _ in $(seq 1 150); do
            if grep -q "authorizationState" "$3" 2>/dev/null; then
              kill "$pid" 2>/dev/null || true
              wait "$pid" 2>/dev/null || true
              exit 0
            fi
            if ! kill -0 "$pid" 2>/dev/null; then
              wait "$pid" || true
              cat "$3" >&2
              exit 1
            fi
            sleep 0.2
          done
          kill "$pid" 2>/dev/null || true
          cat "$3" >&2
          exit 1
        ' _ "$tmp_home" "$out/bin/${finalAttrs.pname}" "$log"

        ! grep -q "Unhandled Exception" "$log"

        # Wayland decoration check: labwc advertises
        # org_kde_kwin_server_decoration_manager with SERVER as the default
        # mode (matching KWin/KDE Plasma). Verify the primary window negotiates
        # CLIENT mode (1) rather than SERVER mode (2) so the compositor does
        # not draw a second title bar above Mithka's own title bar.
        wayland_home="$tmp_home/wayland"
        dbus-run-session --config-file=${dbus}/share/dbus-1/session.conf -- \
          bash -c '
          set -euo pipefail
          export HOME="$1"
          export XDG_DATA_HOME="$1/.local/share"
          export XDG_CONFIG_HOME="$1/.config"
          export XDG_RUNTIME_DIR="$1/run"
          mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_RUNTIME_DIR"
          chmod 700 "$XDG_RUNTIME_DIR"
          export __EGL_VENDOR_LIBRARY_FILENAMES="${mesa}/share/glvnd/egl_vendor.d/50_mesa.json"
          export LIBGL_ALWAYS_SOFTWARE=1
          export WLR_BACKENDS=headless
          export WLR_RENDERER=pixman
          export WLR_LIBINPUT_NO_DEVICES=1
          ${lib.getExe labwc} >"$1/labwc.log" 2>&1 &
          comp_pid=$!
          cleanup() {
            kill "$comp_pid" 2>/dev/null || true
            wait "$comp_pid" 2>/dev/null || true
          }
          trap cleanup EXIT
          sock=""
          for _ in $(seq 1 50); do
            sock="$(find "$XDG_RUNTIME_DIR" -maxdepth 1 -name "wayland-*" -type s | head -n 1 || true)"
            if [ -n "$sock" ]; then
              break
            fi
            if ! kill -0 "$comp_pid" 2>/dev/null; then
              cat "$1/labwc.log" >&2
              exit 1
            fi
            sleep 0.1
          done
          if [ -z "$sock" ]; then
            cat "$1/labwc.log" >&2
            exit 1
          fi
          export WAYLAND_DISPLAY="$(basename "$sock")"
          export GDK_BACKEND=wayland
          export WAYLAND_DEBUG=client
          printf "\n" | ${lib.getExe' gnome-keyring "gnome-keyring-daemon"} --unlock --components=secrets >/dev/null 2>&1
          "$2" >"$3" 2>&1 &
          pid=$!
          for _ in $(seq 1 150); do
            if grep -Eq "org_kde_kwin_server_decoration#[0-9]+\.mode\(1\)" "$3" 2>/dev/null \
              && grep -q "authorizationState" "$3" 2>/dev/null; then
              kill "$pid" 2>/dev/null || true
              wait "$pid" 2>/dev/null || true
              exit 0
            fi
            if ! kill -0 "$pid" 2>/dev/null; then
              wait "$pid" || true
              cat "$3" >&2
              exit 1
            fi
            sleep 0.2
          done
          kill "$pid" 2>/dev/null || true
          cat "$3" >&2
          exit 1
        ' _ "$wayland_home" "$out/bin/${finalAttrs.pname}" "$wayland_log"

        grep -Eq 'org_kde_kwin_server_decoration#[0-9]+\.request_mode\(1\)' "$wayland_log"
        ! grep -Eq 'org_kde_kwin_server_decoration#[0-9]+\.request_mode\(2\)' "$wayland_log"
        ! grep -q "Unhandled Exception" "$wayland_log"

        runHook postInstallCheck
      '';

      # Flutter has already signed the app. Nix's fixup would strip Mach-O files
      # and invalidate those signatures.
      dontFixup = isDarwin;

      passthru = {
        pubspecSource =
          runCommand "mithka-pubspec.lock.json"
            {
              inherit (finalAttrs) src;
              nativeBuildInputs = [ yq-go ];
            }
            ''
              yq eval --output-format=json --prettyPrint "$src/pubspec.lock" > "$out"
            '';

        updateScript = _experimental-update-script-combinators.sequence [
          (
            (gitUpdater {
              ignoredVersions = ".*nightly.*";
              rev-prefix = "v";
            })
            // {
              supportedFeatures = [ ];
            }
          )
          {
            command = [ "${lib.getExe updateMithka}" ];
            supportedFeatures = [ ];
          }
        ];
      };

      meta = {
        description = "Independent Telegram desktop client built with Flutter and TDLib";
        homepage = "https://github.com/iebb/mithka";
        changelog = "https://github.com/iebb/mithka/releases/tag/v${finalAttrs.version}";
        license = lib.licenses.bsd3;
        sourceProvenance = [
          lib.sourceTypes.fromSource
          lib.sourceTypes.binaryNativeCode
        ];
        platforms = lib.platforms.darwin ++ lib.platforms.linux;
        mainProgram = if isDarwin then "Mithka" else "mithka";
      };
    }
    // lib.optionalAttrs isDarwin {
      buildPhase = ''
        runHook preBuild

        flutter build macos --release \
          --dart-define=I_DONT_FUCKING_CARE_ABOUT_TOS=false

        runHook postBuild
      '';

      installPhase = ''
        runHook preInstall

        mkdir -p $out/Applications $out/bin
        cp -a build/macos/Build/Products/Release/Mithka.app $out/Applications/
        cat > $out/bin/Mithka <<EOF
        #!/bin/sh
        exec /usr/bin/open -n -W "$out/Applications/Mithka.app" --args "\$@"
        EOF
        chmod +x $out/bin/Mithka

        runHook postInstall
      '';
    }
  ))
  (
    _:
    lib.optionalAttrs isDarwin { __noChroot = true; }
    // lib.optionalAttrs isLinux {
      # nixpkgs' dartFixupHook quotes the whole runtimeDependencies value,
      # which leaves literal quotes around the first and last library paths.
      # Pass the combined library path as a normal makeWrapper argument.
      extraWrapProgramArgs = [
        "--suffix"
        "LD_LIBRARY_PATH"
        ":"
        (lib.makeLibraryPath linuxLibs)
      ];
    }
  )
