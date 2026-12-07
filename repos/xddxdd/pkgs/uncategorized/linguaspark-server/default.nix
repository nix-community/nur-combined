{
  fetchFromGitHub,
  lib,
  nix-update-script,
  rustPlatform,
  buildArch ? null,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "linguaspark-server";
  version = "0-unstable-2026-12-07";
  src = fetchFromGitHub {
    owner = "LinguaSpark";
    repo = "server";
    rev = "696b06679e678d7135163d1f876a0d8bcd53c9e5";
    fetchSubmodules = true;
    hash = "sha256-zwk8hRFPXGMxUvTGuxPWT7eARTUZJHm+UATJTiuVoYw=";
  };
  __structuredAttrs = true;
  strictDeps = true;
  cargoDeps = rustPlatform.fetchCargoVendor {
    inherit (finalAttrs) pname version src;
    hash = "sha256-dgZ5UBI0cPMh/2VRw/zewTSz40EQlPzk9oXNoF369RQ=";
  };

  env.RUSTFLAGS = lib.optionalString (buildArch != null) "-C target-cpu=${buildArch}";

  # Work around nixpkgs rust 1.95 / LLVM 21.1.8 toolchain mismatch: rustc's
  # stdarch declares the old llvm.x86.avx512.vpdpbusd.512 signature, so
  # compiling rten-gemm's avx512vnni int8 dot path fails. This package never
  # enables avx512vnni at compile time, so disable that path in the vendored
  # rten-gemm crate and fall back to the avx2 path.
  preBuild = ''
    d=$(find "$NIX_BUILD_TOP" -type d -name 'rten-gemm-*' 2>/dev/null | head -n1)
    if [ -z "$d" ]; then
      echo "rten-gemm crate not found in the vendored tree" >&2
      exit 1
    fi
    patch -p1 -d "$d" < ${./rten-gemm-avx512vnni.patch}
  '';

  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--version"
      "branch"
    ];
  };
  meta = {
    mainProgram = finalAttrs.pname;
    maintainers = with lib.maintainers; [ xddxdd ];
    description = "Lightweight multilingual translation service powered by the pure Rust LinguaSpark inference engine, compatible with multiple translation frontend APIs";
    homepage = "https://github.com/LinguaSpark/server";
    license = lib.licenses.agpl3Only;
    platforms = [ "x86_64-linux" ];
  };
})
