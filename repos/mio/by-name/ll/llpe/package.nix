{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  llvmPackages,
  openssl,
  wxwidgets_3_2,
  nix-update-script,
  runCommand,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "llpe";
  version = "0-unstable-2026-12-04";

  src = fetchFromGitHub {
    owner = "smowton";
    repo = "llpe";
    rev = "8905aeda642c5d7e5cd3fb757c3e9897b62d0028";
    hash = "sha256-LmckzcRVK0wf1ycXaSJZa92yrkvdjzUXDPwt2A0lNLI=";
  };

  sourceRoot = "source/llpe";

  patches = [ ./llvm-modern-cxx.patch ];

  nativeBuildInputs = [
    cmake
    llvmPackages.llvm
  ];

  buildInputs = [
    llvmPackages.llvm
    openssl
    wxwidgets_3_2
  ];

  cmakeFlags = [
    "-DCMAKE_POLICY_VERSION_MINIMUM=3.5"
    "-DLLVM_DIR=${llvmPackages.llvm.dev}/lib/cmake/llvm"
  ];

  passthru = {
    updateScript = nix-update-script { };
    tests.smoke = runCommand "llpe-smoke" { } ''
      cat > input.ll <<'EOF'
      define i32 @main() {
      entry:
        ret i32 0
      }
      EOF
      ${llvmPackages.llvm}/bin/opt \
        --load-pass-plugin=${finalAttrs.finalPackage}/lib/llpe/libLLVMLLPEDriver.so \
        --integrator-accept-all \
        -passes=llpe -S input.ll -o output.ll
      grep -q 'define i32 @main.old()' output.ll
      mkdir -p "$out"
      touch "$out/passed"
    '';
  };

  meta = {
    description = "Highly accurate partial evaluator for LLVM IR";
    homepage = "https://github.com/smowton/llpe";
    license = lib.licenses.gpl3Plus;
    platforms = lib.platforms.darwin;
    maintainers = [ ];
  };
})
