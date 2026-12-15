# libghostty-vt: portable terminal-emulation C library from the Ghostty project.
#
# Neovim nightly (>= 2026-12-11, commit ca06828e) links against it
# unconditionally (`find_package(Ghostty REQUIRED)` in src/nvim/CMakeLists.txt),
# but pinned nixpkgs (neovim-unwrapped 0.12.7) doesn't package it yet, so the
# `neovim-unwrapped` override in `../toyvo-neovim` fails at configure time with:
#   Could NOT find Ghostty (missing: GHOSTTY_INCLUDE_DIR GHOSTTY_LIBRARY)
#
# Version MUST stay in sync with neovim's `cmake.deps/deps.txt` (GHOSTTY_URL);
# neovim's MAINTAIN.md says to use the release tarball, not a GitHub archive.
{
  lib,
  stdenv,
  fetchurl,
  zig_0_17,
  pkg-config,
  ...
}:
let
  version = "1.1.0";
  srcHash = "sha256-5rx/Epm1fHTGH7+NigXMECl00KhIcx2uVou3o2Lu5XA=";
  depsHash = "sha256-pBZaOtFhk6B0Drd9GxN51Dz9kPQtQqib90ziF5TrWsg=";
  # Zig's `--system` directory must hold the pre-unpacked dependency packages
  # (hash-named dirs, i.e. Zig's own package-cache layout), exactly as the
  # `-deps.tar.gz` tarball ships them. Unpack the file-tarball into $out so the
  # main build can use it offline (no network in the sandbox).
  deps = stdenv.mkDerivation {
    name = "libghostty-vt-${version}-deps";
    src = fetchurl {
      url = "https://release.files.ghostty.org/libghostty-vt/${version}/libghostty-vt-${version}-deps.tar.gz";
      hash = depsHash;
    };
    dontUnpack = true;
    dontBuild = true;
    installPhase = ''
      runHook preInstall
      mkdir -p $out
      tar -xzf $src -C $out --strip-components=1
      runHook postInstall
    '';
  };
in
stdenv.mkDerivation (finalAttrs: {
  pname = "libghostty-vt";
  inherit version;

  src = fetchurl {
    url = "https://release.files.ghostty.org/libghostty-vt/${version}/libghostty-vt-${version}.tar.gz";
    hash = srcHash;
  };

  strictDeps = true;

  nativeBuildInputs = [
    pkg-config
    zig_0_17
  ];

  dontSetZigDefaultFlags = true;

  # Per upstream PACKAGING-LIBGHOSTTY.md ("Building libghostty-vt for system
  # packages"): offline build against the unpacked deps tarball. The zig
  # setup-hook supplies `--prefix $out` and an empty ZIG_GLOBAL_CACHE_DIR.
  zigBuildFlags = [
    "--system"
    "${deps}"
    "-Dcpu=baseline"
    "-Doptimize=ReleaseFast"
  ];

  doCheck = false;

  meta = {
    description = "Portable terminal-emulation C library (Ghostty VT)";
    homepage = "https://ghostty.org";
    license = lib.licenses.mit;
    platforms = lib.platforms.linux;
    pkgConfigModules = [
      "libghostty-vt"
      "libghostty-vt-static"
    ];
    maintainers = with lib.maintainers; [ toyvo ];
  };
})
