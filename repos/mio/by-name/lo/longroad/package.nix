{
  lib,
  fetchFromGitHub,
  nix,
  nix-update,
  pkgsCross,
  python3,
  writeShellApplication,
}:

let
  mingw = pkgsCross.mingw-msvcrt-x86_64;
in
mingw.rustPlatform.buildRustPackage {
  pname = "longroad";
  version = "0.1.0-unstable-2026-12-03";

  src = fetchFromGitHub {
    owner = "Lesloo";
    repo = "longroad";
    rev = "0f0f770062b3f553c4fcb929d8d7f46f87aa86fa";
    hash = "sha256-thuYyEiRmuwz/hza4Ayv/Ot3PZ1GjlTgdrhp3B4eSw4=";
  };

  cargoHash = "sha256-n/GdUjzjmg2EzljrlkZdPes/z3WlY5IvfTZ7jXjQNJk=";
  cargoBuildFlags = [
    "-p"
    "longroad"
  ];
  buildFeatures = [ "mimalloc" ];

  # Mimalloc uses GCC's emulated thread-local storage. Rust links with
  # -nodefaultlibs, so supply the MinGW threading runtime explicitly.
  RUSTFLAGS = lib.concatMapStringsSep " " (arg: "-C link-arg=${arg}") [
    "${mingw.windows.mcfgthreads}/lib/libmcfgthread.a"
    "-l:libssp.a"
    "-lntdll"
    "-lkernel32"
    "-ladvapi32"
    "-lmsvcrt"
  ];

  doCheck = false; # Cargo's test executables target Windows.

  passthru.updateScript = writeShellApplication {
    name = "update-longroad";
    runtimeInputs = [
      nix
      nix-update
      python3
    ];
    text = ''
      nix-update --flake --version=branch=main longroad "$@"
      source_path=$(nix build .#longroad.src --no-link --print-out-paths)
      python3 - "$source_path/Cargo.toml" <<'PY'
      import pathlib
      import re
      import sys
      import tomllib

      with open(sys.argv[1], "rb") as manifest:
          base = tomllib.load(manifest)["workspace"]["package"]["version"]

      package = pathlib.Path("by-name/lo/longroad/package.nix")
      original = package.read_text()
      updated = re.sub(
          r'(?m)^  version = "[^"]*-unstable-(\d{4}-\d{2}-\d{2})";$',
          lambda match: f'  version = "{base}-unstable-{match[1]}";',
          original,
      )
      if updated != original:
          package.write_text(updated)
      PY
    '';
  };

  meta = {
    description = "Direct3D 12 compatibility runtime for Xbox Series titles on Windows";
    longDescription = ''
      This MinGW build uses the system Direct3D 12 runtime. Upstream's
      side-by-side Agility SDK loading requires its MSVC build.
    '';
    homepage = "https://github.com/Lesloo/longroad";
    license = lib.licenses.gpl3Plus;
    mainProgram = "longroad.exe";
    platforms = [ "x86_64-windows" ];
  };
}
