{
  lib,
  rustPlatform,
  pkg-config,
  apple-sdk_14,
  stdenv,
  libxcb,
  libxkbcommon,
  wayland,
  vulkan-loader,
  libGL,
  fontconfig,
  freetype,
  desktopToDarwinBundle,
  makeWrapper,
  nerd-fonts,
  noto-fonts-color-emoji,
  hack-font,
  tmux,
  libiconv,
  fetchFromGitHub,
  fetchzip,
  applyPatches,
}:

let
  patchedAlacrittyTerminal = applyPatches {
    name = "alacritty_terminal-0.26.0-patched";
    src = fetchzip {
      url = "https://static.crates.io/crates/alacritty_terminal/alacritty_terminal-0.26.0.crate";
      hash = "sha256-L1u/wBu+kzDpnAtGnpPyL8nUx4wQELdOzInlYwml9rw=";
      extension = "tar.gz";
    };
    patches = [ ./patches/alacritty_terminal.patch ];
  };

  patchedGpuiPreLinux = applyPatches {
    name = "gpui-pre-linux-0.3.14-patched";
    src = fetchzip {
      url = "https://static.crates.io/crates/gpui-pre-linux/gpui-pre-linux-0.3.14.crate";
      hash = "sha256-O2MZWsvkGtey5VUZGJFSWWHaeyGFVfUePiNJcHPIJYU=";
      extension = "tar.gz";
    };
    patches = [ ./patches/gpui-pre-linux.patch ];
  };

  patchedGpuiPreWgpu = applyPatches {
    name = "gpui-pre-wgpu-0.3.14-patched";
    src = fetchzip {
      url = "https://static.crates.io/crates/gpui-pre-wgpu/gpui-pre-wgpu-0.3.14.crate";
      hash = "sha256-YeE1X7lGviYBAOlMdAcuFvzhri5P+k1r15fnk7w6H40=";
      extension = "tar.gz";
    };
    patches = [ ./patches/gpui-pre-wgpu.patch ];
  };

  patchedGpuiPreApple = applyPatches {
    name = "gpui-pre-apple-0.3.14-patched";
    src = fetchzip {
      url = "https://static.crates.io/crates/gpui-pre-apple/gpui-pre-apple-0.3.14.crate";
      hash = "sha256-T1y4tkx21pfPuutIjha2rqjxjqBKytvZakCYreQdAls=";
      extension = "tar.gz";
    };
    patches = [ ./patches/gpui-pre-apple.patch ];
  };

  patchedGpuiTerminal = applyPatches {
    name = "gpui-terminal-patched";
    src = fetchFromGitHub {
      owner = "zortax";
      repo = "gpui-terminal";
      rev = "51f0292938876c8da3de03f0139088591e3be518";
      hash = "sha256-TFYuLZcbjaJTyWZWf4lUfblbTz9lufI94fWFJekKqE4=";
    };
    patches = [ ./patches/gpui-terminal.patch ];
  };
in
rustPlatform.buildRustPackage {
  pname = "omnimux";
  version = "0.1.0";

  src = lib.cleanSource ./src;

  cargoLock = {
    lockFile = ./src/Cargo.lock;
    allowBuiltinFetchGit = true;
  };

  postUnpack = ''
    mkdir -p $sourceRoot/vendor
    cp -r ${patchedGpuiTerminal} $sourceRoot/vendor/gpui-terminal
    chmod -R u+w $sourceRoot/vendor/gpui-terminal
    cp -r ${patchedAlacrittyTerminal} $sourceRoot/vendor/alacritty_terminal
    chmod -R u+w $sourceRoot/vendor/alacritty_terminal
    cp -r ${patchedGpuiPreLinux} $sourceRoot/vendor/gpui-pre-linux
    chmod -R u+w $sourceRoot/vendor/gpui-pre-linux
    cp -r ${patchedGpuiPreWgpu} $sourceRoot/vendor/gpui-pre-wgpu
    chmod -R u+w $sourceRoot/vendor/gpui-pre-wgpu
    cp -r ${patchedGpuiPreApple} $sourceRoot/vendor/gpui-pre-apple
    chmod -R u+w $sourceRoot/vendor/gpui-pre-apple
  '';

  nativeBuildInputs = [
    pkg-config
    makeWrapper
  ]
  ++ lib.optional stdenv.hostPlatform.isDarwin desktopToDarwinBundle;

  buildInputs =
    lib.optionals stdenv.hostPlatform.isDarwin [
      apple-sdk_14
      libiconv
    ]
    ++ lib.optionals stdenv.hostPlatform.isLinux [
      libxcb
      libxkbcommon
      wayland
      vulkan-loader
      libGL
      # gpui-pre / zed-font-kit (font-kit feature on gpui-pre-platform)
      fontconfig
      freetype
    ];

  buildFeatures = lib.optionals stdenv.hostPlatform.isDarwin [
    "gpui-platform/runtime_shaders"
  ];

  # Install .desktop + icon on all platforms so Linux gets a launcher entry and
  # Darwin's desktopToDarwinBundle can generate $out/Applications/Omnimux.app.
  # Ship Nerd + emoji for Starship / powerline. On Linux also ship Hack as a
  # last-resort terminal face (GPUI ignores fontconfig's monospace alias).
  postInstall = ''
    install -Dm444 ${./omnimux.desktop} $out/share/applications/omnimux.desktop
    install -Dm444 ${./omnimux.svg} $out/share/icons/hicolor/scalable/apps/omnimux.svg

    mkdir -p $out/share/omnimux/fonts
  ''
  + lib.optionalString stdenv.hostPlatform.isLinux ''
    cp -L ${hack-font}/share/fonts/truetype/Hack-*.ttf \
      $out/share/omnimux/fonts/
  ''
  + ''
    cp -L ${nerd-fonts.symbols-only}/share/fonts/truetype/NerdFonts/Symbols/*.ttf \
      $out/share/omnimux/fonts/
    cp -L ${noto-fonts-color-emoji}/share/fonts/noto/NotoColorEmoji.ttf \
      $out/share/omnimux/fonts/
  '';

  postFixup =
    lib.optionalString stdenv.hostPlatform.isLinux ''
      patchelf $out/bin/omnimux --add-rpath ${
        lib.makeLibraryPath [
          wayland
          vulkan-loader
          libGL
          libxkbcommon
          fontconfig
          freetype
        ]
      }
    ''
    + ''
      wrapProgram $out/bin/omnimux \
        --set OMNIMUX_FONTS_DIR $out/share/omnimux/fonts \
        --prefix PATH : ${lib.makeBinPath [ tmux ]}
    ''
    + lib.optionalString stdenv.hostPlatform.isDarwin ''
      if [ -d "$out/Applications/Omnimux.app/Contents/Resources" ]; then
        mkdir -p "$out/Applications/Omnimux.app/Contents/Resources/fonts"
        cp -L $out/share/omnimux/fonts/*.ttf \
          "$out/Applications/Omnimux.app/Contents/Resources/fonts/"
      fi
      /usr/bin/plutil -insert \
        NSAutoFillRequiresTextContentTypeForOneTimeCodeOnMac \
        -bool true \
        "$out/Applications/Omnimux.app/Contents/Info.plist"
    '';

  doInstallCheck = stdenv.hostPlatform.isDarwin;
  postInstallCheck = lib.optionalString stdenv.hostPlatform.isDarwin ''
    app_info="$out/Applications/Omnimux.app/Contents/Info.plist"
    /usr/bin/plutil -lint "$app_info"
    test "$(/usr/bin/plutil -extract \
      NSAutoFillRequiresTextContentTypeForOneTimeCodeOnMac raw "$app_info")" = true
  '';

  meta = with lib; {
    description = "Omnimux - GPUI terminal multiplexer";
    homepage = "https://github.com/mio-19/omnimux";
    downloadPage = "https://github.com/mio-19/omnimux/releases/tag/rolling";
    license = licenses.mit;
    mainProgram = "omnimux";
    platforms = platforms.unix;
  };
  __noChroot = stdenv.hostPlatform.isDarwin;
}
