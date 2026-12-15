{
  lib,
  rustPlatform,
  fetchFromGitHub,
  makeWrapper,
  pkg-config,
  libxkbcommon,
  xkeyboard-config,
}:

rustPlatform.buildRustPackage {
  pname = "cocoa-way";
  version = "2.1.4";

  src = fetchFromGitHub {
    owner = "J-x-Z";
    repo = "cocoa-way";
    rev = "v2.1.4";
    hash = "sha256-fsv4NVTPmfUkYyefUkVlwCychZq013JlutGqrkmhhSU=";
  };

  cargoHash = "sha256-Lk0pnIKSOK5dhTg82/csWLy4BBy/JawaGzer/VQ3hQY=";

  nativeBuildInputs = [
    makeWrapper
    pkg-config
  ];
  buildInputs = [ libxkbcommon ];

  # The native AppKit integration tests need an interactive macOS session.
  doCheck = false;

  postInstall = ''
    wrapProgram "$out/bin/cocoa-way" \
      --set XKB_CONFIG_ROOT "${xkeyboard-config}/share/X11/xkb"
  '';

  meta = {
    description = "Native macOS Wayland compositor and Linux application control plane";
    homepage = "https://github.com/J-x-Z/cocoa-way";
    license = lib.licenses.gpl3Only;
    platforms = lib.platforms.darwin;
    mainProgram = "cocoa-way";
  };
}
