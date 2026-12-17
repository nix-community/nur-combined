{
  lib,
  stdenv,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  cmake,
  nasm,
  libclang,
  makeWrapper,
  addDriverRunpath,
  alsa-lib,
  fuse3,
  libgbm,
  libglvnd,
  libpulseaudio,
  libva,
  libX11,
  libXcursor,
  libXfixes,
  libXi,
  libXrandr,
  libxcb,
  libxkbcommon,
  pipewire,
  sdl2-compat,
  systemd,
  vulkan-loader,
  wayland,
  zstd,
  noto-fonts-cjk-sans,
  nix-update-script,
}:

let
  version = "1.0.2-beta.15-unstable-2026-12-17";

  src = fetchFromGitHub {
    owner = "DoyoDia";
    repo = "openuuyc-linux";
    rev = "3d9614dbf336080872e923f8c9a3029aa23136ac";
    hash = "sha256-H++IbnCJ89V3wCXNbrm2Flc+ZoNIUiI4STPfsWNUJmg=";
  };

  vkms = rustPlatform.buildRustPackage {
    pname = "openuuyc-vkms";
    inherit version src;

    cargoRoot = "crates/vkms";
    buildAndTestSubdir = "crates/vkms";
    cargoHash = "sha256-KZBV3AfZF3br87OWDGUsqoCStrfKEG6g+E0a3J3kYro=";

    __structuredAttrs = true;
    doCheck = false;

    meta = {
      inherit version;
      description = "Privileged VKMS helper of OpenUUYC";
      homepage = "https://github.com/DoyoDia/openuuyc-linux";
      license = lib.licenses.unfree;
      platforms = [ "x86_64-linux" ];
    };
  };

  runtimeLibraries = [
    alsa-lib
    fuse3
    libgbm
    libglvnd
    libpulseaudio
    libva
    libX11
    libXcursor
    libXfixes
    libXi
    libXrandr
    libxcb
    libxkbcommon
    pipewire
    sdl2-compat
    vulkan-loader
    wayland
    zstd
  ];

  libraryPath = lib.concatStringsSep ":" [
    "/run/opengl-driver/lib"
    (lib.makeLibraryPath runtimeLibraries)
    "${lib.getLib stdenv.cc.libc}/lib"
    (lib.makeLibraryPath [ stdenv.cc.cc.lib ])
    "/usr/lib"
  ];
in
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "openuuyc-unstable";
  inherit version src;

  cargoHash = "sha256-E+1GnrgjbULFIAtKKuWfrkR5BMWw9xKnjW007lBtxfQ=";

  nativeBuildInputs = [
    pkg-config
    cmake
    nasm
    libclang
    makeWrapper
    addDriverRunpath
  ];

  buildInputs = runtimeLibraries;

  env.LIBCLANG_PATH = "${lib.getLib libclang}/lib";

  postPatch = ''
    substituteInPlace src/ui/fonts.rs \
      --replace-fail '"/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc",' \
        '"${noto-fonts-cjk-sans}/share/fonts/opentype/noto-cjk/NotoSansCJK-VF.otf.ttc",'
  '';

  __structuredAttrs = true;
  doCheck = false;

  postInstall = ''
    install -Dm644 packaging/linux/openuuyc.desktop $out/share/applications/openuuyc.desktop
    install -Dm644 assets/icon-256.png $out/share/icons/hicolor/256x256/apps/openuuyc.png
    install -Dm644 packaging/linux/60-openuuyc-uinput.rules $out/lib/udev/rules.d/60-openuuyc-uinput.rules
    install -Dm644 packaging/linux/app-openuuyc.service $out/lib/systemd/user/app-openuuyc.service
    install -Dm644 packaging/linux/openuuyc.service $out/lib/systemd/user/openuuyc.service
    install -Dm644 packaging/linux/openuuyc-vkms.socket $out/lib/systemd/system/openuuyc-vkms.socket
    install -Dm644 packaging/linux/openuuyc-vkms.service $out/lib/systemd/system/openuuyc-vkms.service
    install -Dm644 packaging/linux/openuuyc-host.service $out/lib/systemd/system/openuuyc-host.service
    install -Dm644 packaging/linux/openuuyc-sysusers.conf $out/lib/sysusers.d/openuuyc-sysusers.conf
    install -Dm644 packaging/linux/openuuyc-greeter.desktop $out/share/gdm/greeter/autostart/openuuyc-greeter.desktop
    install -Dm755 ${vkms}/bin/openuuyc-vkms $out/bin/openuuyc-vkms

    substituteInPlace $out/lib/systemd/user/app-openuuyc.service \
      --replace-fail /usr/bin/OpenUUYC $out/bin/OpenUUYC
    substituteInPlace $out/lib/systemd/user/openuuyc.service \
      --replace-fail /usr/bin/systemctl ${lib.getExe' systemd "systemctl"}
    substituteInPlace $out/lib/systemd/system/openuuyc-vkms.service \
      --replace-fail /usr/bin/openuuyc-vkms $out/bin/openuuyc-vkms
    substituteInPlace $out/lib/systemd/system/openuuyc-host.service \
      --replace-fail /usr/bin/OpenUUYC $out/bin/OpenUUYC
    substituteInPlace $out/share/gdm/greeter/autostart/openuuyc-greeter.desktop \
      --replace-fail /usr/bin/OpenUUYC $out/bin/OpenUUYC

    install -Dm644 LICENSE $out/share/licenses/${finalAttrs.pname}/LICENSE
    install -Dm644 THIRD_PARTY_NOTICES $out/share/licenses/${finalAttrs.pname}/THIRD_PARTY_NOTICES
    cp -r assets/licenses $out/share/licenses/${finalAttrs.pname}/licenses
  '';

  postFixup = ''
    addDriverRunpath $out/bin/OpenUUYC
    wrapProgram $out/bin/OpenUUYC \
      --prefix LD_LIBRARY_PATH : ${libraryPath}
  '';

  passthru.updateScript = nix-update-script {
    extraArgs = [ "--version=branch" ];
  };

  meta = {
    description = "Third-party UU Remote client (Linux port, X11 and Wayland)";
    homepage = "https://github.com/DoyoDia/openuuyc-linux";
    downloadPage = "https://github.com/DoyoDia/openuuyc-linux/releases";
    changelog = "https://github.com/DoyoDia/openuuyc-linux/commits/linux-port";
    license = lib.licenses.unfree;
    maintainers = with lib.maintainers; [ VZstless ];
    mainProgram = "OpenUUYC";
    platforms = [ "x86_64-linux" ];
  };
})
