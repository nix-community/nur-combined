{
  cargo,
  desktop-file-utils,
  fetchFromGitLab,
  glib,
  gtk4,
  lib,
  libadwaita,
  libsoup_3,
  meson,
  ninja,
  nix-update-script,
  openssl,
  pkg-config,
  python3,
  rustPlatform,
  rustc,
  sqlite,
  stdenv,
  webkitgtk_6_0,
  wrapGAppsHook4,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "envelope";
  version = "0-unstable-2025-10-04";

  src = fetchFromGitLab {
    domain = "gitlab.gnome.org";
    owner = "felinira";
    repo = "envelope";
    rev = "7a8a3f69abb50168b266b6f2ad394306cf59e43a";
    hash = "sha256-KxuOIbYwLLAtxzUJmamMVQl5gizEkA4Sh4VN8wFYOm8=";
  };

  # rsasl 2.2.0 -> 2.2.1 fixes build for rustc 1.99+.
  # TODO: run `cargo update rsasl 2.2.1` in cargoDeps' prePatch? that should be hash stable.
  patches = [ ./rsasl-2.2.1.patch ];

  cargoDeps = rustPlatform.fetchCargoVendor {
    inherit (finalAttrs)
      pname
      version
      src
      patches
      ;
    hash = "sha256-8Rb8bPf9dOkGgagS2FjU7e+uMPPpJjT39vMLDrm0qUE=";
  };

  depsBuildBuild = [
    pkg-config
  ];

  nativeBuildInputs = [
    cargo
    desktop-file-utils
    meson
    ninja
    pkg-config
    python3
    rustPlatform.cargoSetupHook
    rustc
    sqlite
    wrapGAppsHook4
  ];

  buildInputs = [
    glib
    gtk4
    libadwaita
    libsoup_3
    openssl
    sqlite
    webkitgtk_6_0
  ];

  postPatch = ''
    patchShebangs --build build-aux/meson-cargo-manifest.py

    substituteInPlace src/meson.build \
      --replace-fail \
        "'src' / rust_target / meson.project_name()" \
        "'src' / '${stdenv.hostPlatform.rust.cargoShortTarget}' / rust_target / meson.project_name()"
  '';

  # env."CC_${stdenv.buildPlatform.rust.rustcTarget}" = rust.envVars.ccForBuild; # fixes cross build of sql-macros proc-macro
  env.CARGO_BUILD_TARGET = stdenv.hostPlatform.rust.rustcTargetSpec;
  env.HOST_PKG_CONFIG = "pkg-config"; # sqlx-macros links a proc-macro for the build platform, and uses `$HOST_PKG_CONFIG` to find a suitable libsqlite3
  env.OPENSSL_NO_VENDOR = true; # speculative, to use the nixos openssl
  env.RUSTC_BOOTSTRAP = "envelib";
  env.LIBSQLITE3_SYS_USE_PKG_CONFIG = true;

  strictDeps = true;

  passthru.updateScript = nix-update-script {
    extraArgs = [ "--version=branch" ];
  };

  meta = {
    description = "a mobile-first email client for the GNOME ecosystem";
    homepage = "https://gitlab.gnome.org/felinira/envelope/";
    license = lib.licenses.gpl3Plus;
    maintainers = [ lib.maintainers.colinsane ];
    platforms = lib.platforms.linux;
    mainProgram = "envelope";
  };
})
