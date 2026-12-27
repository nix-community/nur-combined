{
  lib,
  fetchFromGitHub,
  copyDesktopItems,
  libglvnd,
  libx11,
  libxcb,
  libxcursor,
  libxi,
  libxinerama,
  libxkbcommon,
  libxrender,
  libxt,
  makeDesktopItem,
  openssl,
  rustPlatform,
  vulkan-loader,
  wayland,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "steam-optionx";
  version = "1.0.2";

  src = fetchFromGitHub {
    owner = "RoGreat";
    repo = "steam-optionx";
    tag = "v${finalAttrs.version}";
    hash = "sha256-IxEsP617Lk1lwhUaXC7gPoWktBZKQP4f3S0o/rbFJxk=";
  };

  nativeBuildInputs = [
    copyDesktopItems
  ];

  buildInputs = [
    openssl
  ];

  cargoHash = "sha256-32IWKQC0bVyah1yvUFZ0Yf8rhfXyIzuXy7za4/SC1gY=";

  postInstall = ''
    install -Dm444 assets/icon.svg $out/share/icons/hicolor/scalable/apps/steam_optionx.svg
  '';

  postFixup = ''
    patchelf $out/bin/steam-optionx --set-rpath ${
      lib.makeLibraryPath [
        libglvnd # libGL.so libEGL.so
        libx11 # libX11.so libX11-xcb.so
        libxcb # libxcb
        libxcursor # libXcursor.so
        libxi # libXi.so
        libxinerama # libXinerama.so
        libxkbcommon # libxkbcommon.so libxkbcommon-x11.so
        libxrender # libXrender.so
        libxt # libXt.so
        vulkan-loader # libvulkan.so
        wayland # libwayland-egl.so libwayland-client.so
      ]
    };
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "steam-optionx";
      categories = [ "Utility" ];
      comment = "Modify Steam launch options";
      desktopName = "Steam OptionX";
      exec = "steam-optionx";
      icon = "steam_optionx";
    })
  ];

  meta = {
    description = "Modify app launch options in Steam's config file";
    homepage = "https://github.com/RoGreat/steam-optionx";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ RoGreat ];
    platforms = lib.platforms.linux;
    mainProgram = "steam-optionx";
  };
})
