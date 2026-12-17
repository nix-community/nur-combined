{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  ninja,
  pkg-config,
  python3,
  coreutils,
  makeWrapper,
  wayland,
  wayland-protocols,
  wayland-scanner,
  pipewire,
  openssl,
  libffi,
  curl,
  wl-clipboard,
  libnotify,
  libxkbcommon,
  mesa,
  libva,
  cairo,
  pango,
  glib,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "tailremote";
  version = "2.2.0";

  src = fetchFromGitHub {
    owner = "LewisOrton";
    repo = "tailremote";
    rev = "v${finalAttrs.version}";
    hash = "sha256-mvMslrXWk2i3kBfrKVyVNoIr88cmDOXGZaYnZgU+reE=";
  };

  nativeBuildInputs = [
    cmake
    ninja
    pkg-config
    python3
    coreutils
    makeWrapper
    wayland-scanner
  ];

  buildInputs = [
    wayland
    wayland-protocols
    pipewire
    openssl
    libffi
  ];

  postPatch = ''
    # GCC in nixpkgs has no gcc-ar/gcc-ranlib wrappers, so the upstream LTO
    # flags break static archive creation with "plugin needed to handle lto
    # object". Drop LTO; the rest of the Release flags still apply.
    substituteInPlace linux/CMakeLists.txt tailrtc/CMakeLists.txt \
      --replace-fail '-flto=auto' ""

    # Point the built-in web asset lookup at the store path so no --web-dir
    # flag is needed when running the binary directly.
    substituteInPlace linux/src/main.c \
      --replace-fail "/usr/share/tailremote/web" "''${out}/share/tailremote/web"

    # The PATH-override test assumes GNU coreutils live in /usr/bin or /bin.
    substituteInPlace linux/tests/test_proc.c \
      --replace-fail 'PATH=%s:/usr/bin:/bin' "PATH=%s:${coreutils}/bin:/bin" \
      --replace-fail 'PATH=%s:%s:/usr/bin:/bin' "PATH=%s:%s:${coreutils}/bin:/bin" \
      --replace-fail 'char path_env[256];' 'char path_env[512];' \
      --replace-fail 'char path_env[384];' 'char path_env[512];'
  '';

  # The CMake project lives in a subdirectory of the source tree; cmakeDir is
  # resolved relative to the out-of-source build directory.
  cmakeDir = "../linux";
  cmakeFlags = [
    "-DCMAKE_BUILD_TYPE=Release"
    "-DTAILREMOTE_VERSION=${finalAttrs.version}"
  ];

  doCheck = true;

  installPhase = ''
    runHook preInstall

    install -Dm755 tailremote -t $out/bin

    install -Dm755 ../linux/packaging/waybar-tailremote.sh \
      -t $out/share/tailremote
    install -Dm644 ../linux/packaging/tailremote.desktop \
      -t $out/share/applications

    # The upstream desktop file hardcodes /usr/bin/tailremote; the systemd
    # user unit is provided by the NixOS/Home Manager module instead.
    substituteInPlace $out/share/applications/tailremote.desktop \
      --replace-fail /usr/bin/tailremote $out/bin/tailremote

    cp -r ../web $out/share/tailremote/web
    python3 ../scripts/minify-web.py $out/share/tailremote/web

    install -dm755 $out/share/icons/hicolor/scalable/apps
    install -dm755 $out/share/icons/hicolor/180x180/apps
    ln -s $out/share/tailremote/web/icon.svg \
      $out/share/icons/hicolor/scalable/apps/tailremote.svg
    ln -s $out/share/tailremote/web/icon-180.png \
      $out/share/icons/hicolor/180x180/apps/tailremote.png

    runHook postInstall
  '';

  # Several features are loaded lazily with dlopen(), so the corresponding
  # libraries must be reachable by their SONAME at runtime.
  postFixup = ''
    wrapProgram $out/bin/tailremote \
      --prefix PATH : ${
        lib.makeBinPath [
          curl
          wl-clipboard
          libnotify
        ]
      } \
      --prefix LD_LIBRARY_PATH : ${
        lib.makeLibraryPath [
          curl
          libxkbcommon
          mesa
          libva
          cairo
          pango
          glib
          wayland
        ]
      }
  '';

  meta = {
    description = "Fast native remote desktop host for Wayland over Tailscale and LAN";
    homepage = "https://github.com/LewisOrton/tailremote";
    changelog = "https://github.com/LewisOrton/tailremote/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.agpl3Only;
    mainProgram = "tailremote";
    maintainers = with lib.maintainers; [ anas ];
    platforms = lib.platforms.linux;
  };
})
