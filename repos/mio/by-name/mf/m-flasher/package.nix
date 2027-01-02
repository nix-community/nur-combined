{
  lib,
  rustPlatform,
  fetchFromGitHub,
  nix-update-script,
  pkg-config,
  libGL,
  libxkbcommon,
  wayland,
  libX11,
  libXcursor,
  libXi,
  libXrandr,
  udevCheckHook,
}:

let
  version = "0.13.0";
in
rustPlatform.buildRustPackage {
  pname = "m-flasher";
  inherit version;

  src = fetchFromGitHub {
    owner = "tidelands";
    repo = "m-flasher";
    tag = "v${version}";
    hash = "sha256-hXFqh9OKWQ5jd+e9kI7ueGagIZv9VJ+x+OwTM67gv2I=";
  };

  cargoHash = "sha256-1s80ZGietzHDv+NrQdSdYPzg9QWETyeoVwDHcvuLtlk=";

  nativeBuildInputs = [
    pkg-config
    udevCheckHook
  ];

  buildInputs = [
    libGL
    libxkbcommon
    wayland
    libX11
    libXcursor
    libXi
    libXrandr
  ];

  postInstall = ''
    install -Dm644 linux/70-m-flasher.rules $out/lib/udev/rules.d/70-m-flasher.rules
    install -Dm644 linux/package/modules-load.conf $out/lib/modules-load.d/m-flasher.conf
    install -Dm644 linux/package/io.github.jvitkauskas.m-flasher.desktop \
      $out/share/applications/io.github.jvitkauskas.m-flasher.desktop
    install -Dm644 linux/package/io.github.jvitkauskas.m-flasher.metainfo.xml \
      $out/share/metainfo/io.github.jvitkauskas.m-flasher.metainfo.xml
    install -Dm644 linux/m-flasher.png \
      $out/share/icons/hicolor/256x256/apps/io.github.jvitkauskas.m-flasher.png
    install -Dm644 linux/package/m-flasher.1 $out/share/man/man1/m-flasher.1
  '';

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Firmware backup and flasher for M-VAVE FM-1 and SMK-37 synthesizers";
    longDescription = ''
      Back up, restore and reinstall the firmware of an M-VAVE FM-1 or SMK-37
      Pro / Elite over USB, and install m-bootloader. It talks to the chip's
      built-in USB download mode, so it also works when the firmware on the
      unit is broken. A window and a command line.
    '';
    homepage = "https://github.com/tidelands/m-flasher";
    changelog = "https://github.com/tidelands/m-flasher/releases/tag/v${version}";
    license = lib.licenses.mit;
    mainProgram = "m-flasher";
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
  };
}
