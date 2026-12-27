{
  lib,
  stdenv,
  rustPlatform,
  flutter,
  fetchFromGitHub,
  pkg-config,
  cmake,
  perl,
  protobuf,
  git,
  llvmPackages,
  libsecret,
  libayatana-appindicator,
  libnotify,
  gtk3,
  glib,
  dbus,
  systemd,
  libxkbcommon,
  libx11,
  libxext,
  libxfixes,
  libxi,
  libxrandr,
  libxcursor,
  libxinerama,
  libxrender,
  libxdamage,
  libxcomposite,
  libxscrnsaver,
  libxtst,
  writeShellApplication,
  nix,
  yq-go,
  cacert,
  python3,
}:
let
  version = "0.4.1";
  src = fetchFromGitHub {
    owner = "GeorgeXie2333";
    repo = "usque-app";
    tag = "v${version}";
    hash = "sha256-/O79XIuEihvqqdRNIPU/75IKT/5d7Lc+gtmLTcaXB2w=";
  };
  sidecars = rustPlatform.buildRustPackage {
    pname = "usque-app-sidecars";
    inherit version src;
    cargoLock.lockFile = ./Cargo.lock;
    patches = [ ./mbedtls-build-dir.patch ];
    cargoBuildFlags = [
      "--package=usque-engine"
      "--package=usque-agent"
      "--package=usque-update"
    ];
    nativeBuildInputs = [
      pkg-config
      cmake
      perl
      protobuf
      git
      llvmPackages.libclang
    ];
    LIBCLANG_PATH = "${llvmPackages.libclang.lib}/lib";
    BINDGEN_EXTRA_CLANG_ARGS = "-isystem ${stdenv.cc.libc.dev}/include";
    buildInputs = [
      libsecret
      dbus
      systemd
    ];
    # Upstream's Linux release path compiles these sidecars and runs the Linux
    # package contract checks separately; cargo tests cover the full workspace.
    doCheck = false;
    postPatch = ''
      sed -i '1i #![recursion_limit = "256"]' crates/usque-engine/src/lib.rs
    '';
    postInstall = ''
      mkdir -p $out/bin
      for program in usque-engine usque-agent usque-update; do
        install -m755 target/*/release/$program $out/bin/$program
      done
    '';
  };
in
flutter.buildFlutterApplication {
  pname = "usque-app";
  inherit version src;
  sourceRoot = "source/apps/usque_gui";
  # Flutter 3.50 added listen to its generated package graph; this compatible
  # transitive entry is absent from upstream's older pubspec.lock.
  pubspecLock = lib.importJSON ./pubspec.lock.json;
  gitHashes = { };

  nativeBuildInputs = [ pkg-config ];
  buildInputs = [
    gtk3
    glib
    libsecret
    libayatana-appindicator
    libnotify
    dbus
    systemd
    libxkbcommon
    libx11
    libxext
    libxfixes
    libxi
    libxrandr
    libxcursor
    libxinerama
    libxrender
    libxdamage
    libxcomposite
    libxscrnsaver
    libxtst
  ];

  postInstall = ''
    for program in usque-engine usque-agent usque-update; do
      install -m755 ${sidecars}/bin/$program $out/app/usque-app/$program
    done
  '';

  passthru.updateScript = writeShellApplication {
    name = "update-usque-app";
    runtimeInputs = [
      git
      nix
      yq-go
      python3
    ];
    text = ''
      export SSL_CERT_FILE="${cacert}/etc/ssl/certs/ca-bundle.crt"
      exec python3 ${./update.py}
    '';
  };

  meta = {
    description = "Unofficial Cloudflare WARP compatible client with a Flutter interface";
    homepage = "https://github.com/GeorgeXie2333/usque-app";
    license = lib.licenses.mit;
    mainProgram = "usque";
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
  };
}
