{
  lib,
  flutter,
  fetchFromGitHub,
  copyDesktopItems,
  makeDesktopItem,
  runCommand,
  yq-go,
  dart,
  geoclue2,
  git,
  nix,
  nix-prefetch-git,
  nix-update,
  python3,
  writeShellApplication,
}:

flutter.buildFlutterApplication rec {
  pname = "rain";
  version = "1.4.0";

  src = fetchFromGitHub {
    owner = "darkmoonight";
    repo = "Rain";
    tag = "v${version}";
    hash = "sha256-dvQ/qONu7f+VfIqWUX6El3RBO8D9h+jpN5mrB0lyUWs=";
  };

  pubspecLock =
    let
      lock = lib.importJSON ./pubspec.lock.json;
    in
    lock
    // {
      packages = {
        # Flutter 3.50+ SDK depends on listen, which older upstream pubspec.lock files omit.
        listen = {
          dependency = "transitive";
          description = {
            name = "listen";
            sha256 = "47501a08016a43fcad79252439d723f50f14f88fa7bfd8a177e0a417e5c9e1f2";
            url = "https://pub.dev";
          };
          source = "hosted";
          version = "1.0.1";
        };
      }
      // lock.packages;
    };
  gitHashes = lib.importJSON ./git-hashes.json;

  nativeBuildInputs = [
    copyDesktopItems
  ];

  buildInputs = [
    geoclue2
  ];

  desktopItems = [
    (makeDesktopItem {
      name = "rain";
      exec = "rain";
      icon = "rain";
      desktopName = "Rain";
      comment = "Weather application";
      categories = [ "Utility" ];
    })
  ];

  postPatch = ''
    # Force Flutter to regenerate plugin registrants with added deps.
    rm -f linux/flutter/generated_plugin_registrant.cc \
      linux/flutter/generated_plugin_registrant.h \
      linux/flutter/generated_plugins.cmake

    # Remove default-flavor (gms) from pubspec.yaml so Flutter 3.47+ outputs
    # to the standard build/linux/<arch>/release/bundle path that
    # buildFlutterApplication's installPhase glob expects.
    sed -i '/default-flavor:/d' pubspec.yaml
  '';

  patches = [
    ./geolocator-linux-register.patch
  ];

  postInstall = ''
    install -Dm644 assets/icons/icon.png \
      $out/share/icons/hicolor/512x512/apps/rain.png
  '';

  # Ensure Isar can dlopen libisar.so when the binary is invoked via a symlink.
  extraWrapProgramArgs = [
    "--prefix"
    "LD_LIBRARY_PATH"
    ":"
    "${builtins.placeholder "out"}/app/${pname}/lib"
  ];

  passthru = {
    pubspecSource =
      runCommand "pubspec.lock.json"
        {
          inherit src;
          nativeBuildInputs = [ yq-go ];
        }
        ''
          yq eval --output-format=json --prettyPrint $src/pubspec.lock > "$out"
        '';
    updateScript = writeShellApplication {
      name = "update-rain";
      runtimeInputs = [
        git
        nix
        nix-prefetch-git
        nix-update
        python3
      ];
      text = ''
        cd "$(git rev-parse --show-toplevel)"
        nix-update --flake --src-only --version-regex '^v([0-9.]+)$' rain "$@"
        system=$(nix eval --raw --impure --expr builtins.currentSystem)
        lock=$(nix build --no-link --print-out-paths ".#legacyPackages.$system.rain.pubspecSource")
        package_dir=by-name/ra/rain
        cp --no-preserve=mode "$lock" "$package_dir/pubspec.lock.json"
        python3 ${dart.fetchGitHashesScript} \
          --input "$package_dir/pubspec.lock.json" \
          --output "$package_dir/git-hashes.json"
      '';
    };
  };

  meta = {
    description = "Weather application";
    homepage = "https://github.com/darkmoonight/Rain";
    license = lib.licenses.mit;
    mainProgram = "rain";
    platforms = lib.platforms.linux;
  };
}
