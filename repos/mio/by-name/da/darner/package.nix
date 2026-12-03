{
  lib,
  pkgsCross,
  fetchFromGitea,
  nix,
  nix-update,
  writeShellApplication,
}:

let
  mingw = pkgsCross.mingw-msvcrt-x86_64;
in
mingw.rustPlatform.buildRustPackage (finalAttrs: {
  pname = "darner";
  version = "2026.12.02.02";

  src = fetchFromGitea {
    domain = "codefloe.com";
    owner = "TrustNo1";
    repo = "Darner";
    tag = "v${finalAttrs.version}";
    hash = "sha256-f3SjvmAYcZPbgnkmtad2e+NLMHiHuY0ME0LxsjpMlNw=";
  };

  cargoHash = "sha256-e2Ftn5tmrBGGnO7mr+uMABkkCFtYCnRuym7fkgfq+Ac=";
  cargoBuildFlags = [
    "-p"
    "darner"
  ];
  # Mimalloc's C thread-local storage pulls in GCC's emutls implementation.
  # Rust passes -nodefaultlibs, so link GCC's MinGW threading runtime explicitly.
  RUSTFLAGS = lib.concatMapStringsSep " " (arg: "-C link-arg=${arg}") [
    "${mingw.windows.mcfgthreads}/lib/libmcfgthread.a"
    "-l:libssp.a"
    "-lntdll"
    "-lkernel32"
    "-ladvapi32"
    "-lmsvcrt"
  ];

  doCheck = false; # The test binaries target Windows.

  passthru.updateScript = writeShellApplication {
    name = "update-darner";
    runtimeInputs = [
      nix
      nix-update
    ];
    text = ''
      nix-update --flake --version-regex '^v([0-9.]+)$' darner
    '';
  };

  meta = {
    description = "Xbox Series X|S emulator for Windows";
    homepage = "https://codefloe.com/TrustNo1/Darner";
    license = lib.licenses.gpl3Plus;
    mainProgram = "darner.exe";
    platforms = [ "x86_64-windows" ];
  };
})
