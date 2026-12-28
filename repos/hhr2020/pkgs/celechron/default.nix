{
  copyDesktopItems,
  dart,
  imagemagick,
  lib,
  libsecret,
  flutter,
  fetchFromGitHub,
  makeDesktopItem,
  git,
  jq,
  nix-prefetch-git,
  nix-update,
  python3,
  writeShellApplication,
  yq-go,
}:
let
  version = "1.3.1";

  src = fetchFromGitHub {
    owner = "Celechron";
    repo = "Celechron";
    tag = version;
    hash = "sha256-voaxoEnbgOMd8hSMfMf266lJgqthQWNkwHMXiDypebQ=";
  };
in
flutter.buildFlutterApplication {
  inherit src version;
  pname = "celechron";

  patches = [
    ./0001-fix-title-bar.patch
  ];

  pubspecLock = lib.importJSON ./pubspec.lock.json;

  gitHashes = lib.importJSON ./git-hashes.json;

  buildInputs = [
    libsecret
  ];

  nativeBuildInputs = [
    copyDesktopItems
    imagemagick
  ];

  # Wait for upstream to upgrade flutter_secure_storage to 10.0.0
  env.CXXFLAGS = "-Wno-deprecated-literal-operator";

  postInstall = ''
    # Generate and install icon files
    for size in 16 32 48 64 72 96 128 192 256 512 1024; do
      mkdir -p $out/share/icons/hicolor/"$size"x"$size"/apps
      magick assets/logo.png \
        -resize "$size"x"$size" \
        $out/share/icons/hicolor/"$size"x"$size"/apps/celechron.png
    done
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "xyz.nosig.celechron";
      exec = "celechron";
      icon = "celechron";
      desktopName = "Celechron";
      genericName = "Celechron";
      startupWMClass = "xyz.nosig.celechron";
      comment = "服务于浙大学生的时间管理器";
      categories = [
        "Education"
        "Utility"
      ];
    })
  ];

  passthru.updateScript = lib.getExe (writeShellApplication {
    name = "update-celechron";
    runtimeInputs = [
      flutter
      git
      jq
      nix-prefetch-git
      nix-update
      python3
      yq-go
    ];
    text = ''
      nix-update celechron
      newVersion=$(nix eval --raw -f . celechron.version)
      if [[ "$newVersion" == "${version}" ]]; then
        exit 0
      fi

      # Re-evaluate after nix-update so we resolve the new release's pubspec.yaml.
      src=$(nix-build --no-out-link -A celechron.src)
      tmp=$(mktemp -d)
      trap 'rm -rf "$tmp"' EXIT
      cp -R "$src" "$tmp/src"
      chmod -R u+w "$tmp/src"
      (
        cd "$tmp/src"
        flutter --no-version-check --suppress-analytics pub get
      )

      lock="$tmp/pubspec.lock.json"
      hashes="$tmp/git-hashes.json"
      yq -o=json '.' "$tmp/src/pubspec.lock" > "$lock"
      jq -e '.packages.flutter.source == "sdk"' "$lock" > /dev/null
      python3 ${dart.fetchGitHashesScript} --input "$lock" --output "$hashes"
      jq -e --slurpfile hashes "$hashes" '
        (.packages | with_entries(select(.value.source == "git")) | keys) == ($hashes[0] | keys)
      ' "$lock" > /dev/null

      cp "$lock" "$hashes" pkgs/celechron/
    '';
  });

  meta = {
    description = "服务于浙大学生的时间管理器";
    homepage = "https://github.com/Celechron/Celechron";
    license = lib.licenses.gpl3Only;
    maintainers = with lib.maintainers; [ hhr2020 ];
    mainProgram = "celechron";
    platforms = lib.platforms.all;
  };
}
