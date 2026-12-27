{
  lib,
  stdenv,
  fetchFromGitHub,
  lld,
  rustPlatform,
  bun,
  nodejs_22,
  cargo-tauri,
  pkg-config,
  openssl,
  zstd,
  makeWrapper,
  git,
  nix,
  python3,
  writeShellApplication,
  nix-update,
  cacert,
  # Linux GUI deps
  glib-networking,
  webkitgtk_4_1,
  gtk3,
  glib,
  cairo,
  pango,
  gdk-pixbuf,
  librsvg,
  dbus,
  libayatana-appindicator,
  cmake,
  gcc,
  ninja,
  perl,
  sqlite,
  wrapGAppsHook4,
}:

let
  version = "0.19.0";
  src = fetchFromGitHub {
    owner = "open-pencil";
    repo = "open-pencil";
    tag = "v${version}";
    hash = "sha256-EMviVM51Y3eJEnWKKup+HONPxKVfsP/0UUJ0D8dVqV4=";
  };

  srcWithDeps = stdenv.mkDerivation {
    pname = "open-pencil-src-with-deps";
    inherit version src;
    nativeBuildInputs = [ bun ];
    outputHashMode = "recursive";
    outputHashAlgo = "sha256";
    outputHash = "sha256-VlthufaJbvbuSiY86Uo0mgUmmpwKRvoqJUECyVQYJs8=";
    dontConfigure = true;
    dontBuild = true;
    dontFixup = true;
    installPhase = ''
      export HOME="$TMPDIR/home"
      mkdir -p "$HOME"
      bun install --frozen-lockfile
      mkdir -p "$out"
      cp -a . "$out/"
    '';
  };
in
rustPlatform.buildRustPackage {
  pname = "open-pencil";
  inherit version;
  src = srcWithDeps;

  cargoRoot = ".";
  buildAndTestSubdir = ".";
  cargoBuildFlags = [
    "-p"
    "open_pencil"
  ];

  cargoHash = "sha256-ig7LMmAcQzkYgHhnFnhnXE5ZLa6peXjZDB46gYpeY3Y=";

  npmRoot = ".";
  # We manage bun deps ourselves.

  nativeBuildInputs = [
    cargo-tauri.hook
    bun
    nodejs_22
    cmake
    gcc
    git
    lld
    ninja
    perl
    pkg-config
    python3
    sqlite
    wrapGAppsHook4
  ];

  buildInputs = [
    gcc.cc.lib
    glib-networking
    openssl
    webkitgtk_4_1
    gtk3
    glib
    cairo
    pango
    gdk-pixbuf
    librsvg
    dbus
    libayatana-appindicator
  ];

  postPatch = ''
    export LD_LIBRARY_PATH="${gcc.cc.lib}/lib:$LD_LIBRARY_PATH"
    chmod -R u+w .
    patchShebangs .

    export CI=true

    # Disable updater artifact signing (no private key available in the build).
    substituteInPlace desktop/tauri.conf.json \
      --replace-fail '"createUpdaterArtifacts": true' '"createUpdaterArtifacts": false'
  '';

  doCheck = false;

  meta = {
    description = "AI-native design editor. Open-source Figma alternative.";
    homepage = "https://github.com/open-pencil/open-pencil";
    license = lib.licenses.mit;
    platforms = lib.platforms.linux;
    mainProgram = "OpenPencil";
  };
}
