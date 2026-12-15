{
  lib,
  stdenv,
  rustPlatform,
  fetchFromGitHub,
  fetchurl,
  imagemagick,
  libicns,
  oniguruma,
  pkg-config,
  python3,
  # Darwin
  sqlite,
  # Linux
  cmake,
  openssl,
  fcitx5,
  nlohmann_json,
  libxkbcommon,
  wayland,
  libx11,
  libxcursor,
  libxi,
  libxrandr,
  dejavu_fonts,
  noto-fonts-cjk-sans,
  noto-fonts-color-emoji,
}:

let
  # Bundled dictionaries and models, as tools/release/{dicts,models}.lock pin
  # them at the source tag (update.sh copies them here).
  data = lib.importJSON ./data.json;
  platform = if isDarwin then "macos" else "linux";
  dicts = map (dict: {
    path = "dicts/${dict.tag}.qjz";
    src = fetchurl {
      url = "https://github.com/qingjian-team/qingjian-dicts/releases/download/${dict.tag}/${dict.id}.qjz";
      inherit (dict) sha256;
    };
  }) data.dicts;
  models = map (model: {
    path = "models/${model.tag}.tar.gz";
    parts = map (
      part:
      fetchurl {
        url = "https://github.com/qingjian-team/qingjian-models/releases/download/${model.tag}/${part.name}";
        inherit (part) sha256;
      }
    ) model.parts;
  }) (lib.filter (model: model.platforms == [ ] || lib.elem platform model.platforms) data.models);

  inherit (stdenv.hostPlatform) isDarwin isLinux;
in
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "qingjian";
  version = "0.4.1";

  src = fetchFromGitHub {
    owner = "qingjian-team";
    repo = "qingjian";
    tag = "v${finalAttrs.version}";
    hash = "sha256-tPyPmteBDXQ7ZqelRhRaPg4UVW/GdZy7OQ9h5IJd/HI=";
  };

  cargoHash = "sha256-/8KtI+xCEk4AHj13D8uhxUVtcJUq94FDFgtkPJXA0SA=";

  nativeBuildInputs = [
    pkg-config
    python3
  ]
  ++ lib.optionals isDarwin [
    imagemagick
    libicns
  ]
  ++ lib.optionals isLinux [
    cmake
  ];

  # nixpkgs sets RUSTONIG_SYSTEM_LIBONIG, so onig_sys links the system library
  buildInputs = [
    oniguruma
  ]
  # The clipboard app's rusqlite; nixpkgs sets LIBSQLITE3_SYS_USE_PKG_CONFIG
  ++ lib.optionals isDarwin [
    sqlite
  ]
  ++ lib.optionals isLinux [
    openssl
    fcitx5
    nlohmann_json
  ];

  # The fcitx5 addon is built by hand after cargo, not as the top-level project.
  dontUseCmakeConfigure = true;

  cargoBuildFlags = [
    # Upstream pins rustc 1.100 but builds on 1.99; drop once nixpkgs has 1.100.
    "--ignore-rust-version"
    "-p"
    "qingjian-settings"
  ]
  ++ (
    if isDarwin then
      [
        "-p"
        "qingjian-macos"
        "-p"
        "qingjian-clipboard-app"
      ]
    else
      [
        "-p"
        "qingjian-linux-server"
      ]
  );

  env.QINGJIAN_BUILD = "nix · ${finalAttrs.version}";

  # bamboo-slip loads fonts from a fixed list of FHS paths (no fontconfig);
  # append store fonts so the FHS ones still win where they exist.
  postPatch = lib.optionalString isLinux ''
    substituteInPlace crates/bamboo-slip/src/fonts/linux.rs \
      --replace-fail '"/usr/local/share/fonts/dejavu/DejaVuSans.ttf",' \
        '"/usr/local/share/fonts/dejavu/DejaVuSans.ttf", "${dejavu_fonts}/share/fonts/truetype/DejaVuSans.ttf",' \
      --replace-fail '"/usr/local/share/fonts/noto/NotoSans-Bold.ttf",' \
        '"/usr/local/share/fonts/noto/NotoSans-Bold.ttf", "${dejavu_fonts}/share/fonts/truetype/DejaVuSans-Bold.ttf",' \
      --replace-fail '"/usr/local/share/fonts/noto/NotoSansCJKsc-Regular.otf",' \
        '"/usr/local/share/fonts/noto/NotoSansCJKsc-Regular.otf", "${noto-fonts-cjk-sans}/share/fonts/opentype/noto-cjk/NotoSansCJK-VF.otf.ttc",' \
      --replace-fail '"/usr/local/share/fonts/noto/NotoColorEmoji.ttf",' \
        '"/usr/local/share/fonts/noto/NotoColorEmoji.ttf", "${noto-fonts-color-emoji}/share/fonts/noto/NotoColorEmoji.ttf",'
  '';

  # Not postUnpack: the cargo vendor derivation inherits it.
  # Upstream's fetch scripts find their download cache full, so they only
  # verify it and unpack into data/; files.py checks the same cache.
  preBuild = ''
    mkdir -p target/release-data/{dicts,models}
    ${lib.concatMapStrings (dict: "ln -s ${dict.src} target/release-data/${dict.path}\n") dicts}
    ${lib.concatMapStrings (
      model: "cat ${toString model.parts} > target/release-data/${model.path}\n"
    ) models}
    python3 tools/release/dicts-fetch.py
    python3 tools/release/models-fetch.py --platform ${platform}
  '';

  postBuild = lib.optionalString isLinux ''
    cmake -S apps/linux/fcitx5 -B build-fcitx5 \
      -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=OFF -DCMAKE_INSTALL_PREFIX=$out
    cmake --build build-fcitx5 --parallel $NIX_BUILD_CORES
  '';

  doCheck = false;

  installPhase =
    if isDarwin then
      ''
        runHook preInstall

        # Mirrors apps/macos/scripts/bundle.sh, minus PlistBuddy/sips/iconutil/codesign.
        bin=target/${stdenv.hostPlatform.rust.cargoShortTarget}/release
        app="$out/Library/Input Methods/Qingjian.app"
        res="$app/Contents/Resources"
        settings="$app/Contents/Applications/QingjianSettings.app"
        clipboard="$app/Contents/Applications/QingjianClipboard.app"
        mkdir -p "$app/Contents/MacOS" "$res" "$settings/Contents/MacOS" "$settings/Contents/Resources" \
          "$clipboard/Contents/MacOS" "$clipboard/Contents/Resources"

        # Short version from each app's crate; the build number must grow across releases.
        writePlist() {
          local version
          version=$(sed -n 's/^version = "\(.*\)"/\1/p' "$2" | head -1)
          sed -e "/CFBundleShortVersionString/{n;s|>.*<|>$version<|;}" \
            -e '/CFBundleVersion</{n;s|>.*<|>${finalAttrs.version}<|;}' "$1" > "$3"
        }
        install -m755 $bin/qingjian-macos "$app/Contents/MacOS/"
        install -m755 $bin/qingjian-settings "$settings/Contents/MacOS/"
        install -m755 $bin/qingjian-clipboard "$clipboard/Contents/MacOS/"
        writePlist apps/macos/Info.plist apps/macos/Cargo.toml "$app/Contents/Info.plist"
        writePlist apps/settings/macos/Info.plist apps/settings/Cargo.toml "$settings/Contents/Info.plist"
        writePlist apps/clipboard/macos/Info.plist apps/clipboard/Cargo.toml "$clipboard/Contents/Info.plist"
        for a in "$app" "$settings" "$clipboard"; do printf 'APPL????' > "$a/Contents/PkgInfo"; done

        cp -R apps/macos/resources/*.lproj "$res/"
        cp assets/emoji/*.tsv assets/levels/levels-*.tsv data/generated/zhangju-full.qjm "$res/"
        # Every dictionary dicts.lock lists, at its installed path
        while read -r _ _ _ installed; do
          install -Dm644 "data/generated/$installed" "$res/$installed"
        done < <(grep -v '^#' tools/release/dicts.lock)
        cp assets/stroke/LICENSE-CNS11643.txt "$res/codes/"
        cp assets/icon/menu.pdf "$res/qingjian-menu.pdf"

        for size in 16 32 128 256 512; do
          magick assets/icon/macos/app.png -resize ''${size}x$size icon_$size.png
        done
        png2icns "$res/Qingjian.icns" icon_{16,32,128,256,512}.png
        cp "$res/Qingjian.icns" "$settings/Contents/Resources/"
        cp "$res/Qingjian.icns" "$clipboard/Contents/Resources/"

        # No bin/ symlink: --register registers NSBundle.mainBundle, which a symlink resolves to bin/.
        # Install the bundle into ~/Library/Input Methods and run --register from there.

        runHook postInstall
      ''
    else
      ''
        runHook preInstall

        # Mirrors apps/linux/scripts/install.sh + files.py, at a store prefix.
        bin=target/${stdenv.hostPlatform.rust.cargoShortTarget}/release
        install -Dm755 -t $out/bin $bin/qingjian-linux-server $bin/qingjian-settings
        # lib/fcitx5/qingjian.so and share/fcitx5/{addon,inputmethod}/qingjian.conf
        cmake --install build-fcitx5

        # The server looks for <exe>/../share/qingjian/resources
        python3 apps/linux/scripts/files.py resources $out/share/qingjian/resources --root "$PWD"

        mkdir -p $out/lib/systemd/user $out/share/applications
        sed "s|@EXEC@|$out/bin/qingjian-linux-server|" apps/linux/scripts/qingjian-server.service.in \
          > $out/lib/systemd/user/qingjian-server.service
        sed "s|^Exec=qingjian-settings$|Exec=$out/bin/qingjian-settings|" apps/settings/linux/qingjian-settings.desktop \
          > $out/share/applications/qingjian-settings.desktop
        for size in 16 22 24 32 48 64 128 256; do
          install -Dm644 assets/icon/linux/hicolor/''${size}x$size/apps/qingjian.png \
            $out/share/icons/hicolor/''${size}x$size/apps/qingjian.png
        done
        install -Dm644 -t $out/share/licenses/qingjian LICENSE assets/stroke/LICENSE-CNS11643.txt

        runHook postInstall
      '';

  # winit / softbuffer / arboard dlopen the windowing libraries.
  postFixup = lib.optionalString isLinux ''
    patchelf --add-rpath ${
      lib.makeLibraryPath [
        libxkbcommon
        wayland
        libx11
        libxcursor
        libxi
        libxrandr
      ]
    } $out/bin/qingjian-settings
  '';

  meta = {
    description = "Pinyin input method that shows a translation of each candidate in the language you are learning";
    longDescription = ''
      On macOS this is the input method bundle. On Linux it is the engine
      server (a systemd user service), the fcitx5 addon that talks to it,
      and the settings app.
    '';
    homepage = "https://qingjian.app";
    changelog = "https://github.com/qingjian-team/qingjian/releases/tag/v${finalAttrs.version}";
    # Code is GPL-3.0+; the rest covers the bundled dictionaries, glossaries and code tables.
    license = with lib.licenses; [
      gpl3Plus
      mit
      unicode-30
      cc-by-sa-40
      cc-by-40
      ofl
      asl20
    ];
    maintainers = with lib.maintainers; [ congee ];
    platforms = [
      "aarch64-darwin"
      "x86_64-linux"
      "aarch64-linux"
    ];
  }
  // lib.optionalAttrs isLinux { mainProgram = "qingjian-linux-server"; };
})
