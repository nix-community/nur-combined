{
  lib,
  stdenv,
  rustPlatform,
  fetchFromGitHub,
  autoPatchelfHook,
  makeWrapper,
  makeDesktopItem,
  pkg-config,
  libxcb,
  libx11,
  libxcursor,
  libxi,
  libxrandr,
  wayland,
  libxkbcommon,
  libGL,
  vulkan-loader,
  nix-update-script,
}:

let
  pname = "hammerpro";
  version = "2.5.3";

  runtimeLibs = [
    stdenv.cc.cc.lib
    wayland
    libxkbcommon
    libxcb
    libx11
    libxcursor
    libxi
    libxrandr
    libGL
    vulkan-loader
  ];

  desktopItem = makeDesktopItem {
    name = pname;
    exec = "${pname}";
    icon = pname;
    desktopName = "Hammer Pro";
    comment = "Garry's Mod map editor";
    categories = [ "Development" "Graphics" ];
    startupNotify = true;
    startupWMClass = "hammerpro";
  };
in

rustPlatform.buildRustPackage (finalAttrs: {
  inherit pname version;

  src = fetchFromGitHub {
    owner = "oracleidt";
    repo = "hammerpro";
    rev = "v${finalAttrs.version}";
    hash = "sha256-qeINE5yELw8O/LpD7ysdXSQCIGXusdFtPGkGvrakoW0=";
  };

  cargoHash = "sha256-D8CDwcrmuGJV3BRp+cgGVj9LQBut2rkjQ9HaohIMM2c=";
  cargoBuildFlags = [ "--package" "hammerpro" ];
  # The upstream suite contains Windows-only and Windows-path assumptions.
  doCheck = false;
  
  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
    pkg-config
  ];

  buildInputs = runtimeLibs;

  runtimeDependencies = runtimeLibs;

  postInstall = ''
    mkdir -p $out/share/applications
    install -m 444 -D ${desktopItem}/share/applications/${pname}.desktop \
      $out/share/applications/${pname}.desktop
    install -Dm644 assets/hammer-pro.png \
      $out/share/icons/hicolor/256x256/apps/hammerpro.png

    wrapProgram $out/bin/hammerpro \
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath runtimeLibs}
  '';

  passthru.updateScript = nix-update-script { };

  meta = with lib; {
    description = "Garry's Mod map editor";
    homepage = "https://github.com/oracleidt/hammerpro";
    license = [ licenses.mit  ];
    sourceProvenance = with sourceTypes; [ fromSource ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "hammerpro";
  };
})