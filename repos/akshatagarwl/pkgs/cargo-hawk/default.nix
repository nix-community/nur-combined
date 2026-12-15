# astral-sh/hawk release binaries. Source builds need Rust 1.100 with
# rustc-dev, newer than nixpkgs ships. At run time cargo-hawk-driver loads librustc_driver from the
# rustup toolchain it asks for, so that library is left unresolved here.
{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
}: let
  targets = {
    aarch64-darwin = {
      triple = "aarch64-apple-darwin";
      hash = "sha256-lrqfFQOhlOuHE/AG3yhugqCSmfP9c+su/5jMPODUzYI=";
    };
    aarch64-linux = {
      triple = "aarch64-unknown-linux-gnu";
      hash = "sha256-sHjCULP3QrEQupwskGQI3RmNCKSn6AXszFuDtvoKHSI=";
    };
    x86_64-linux = {
      triple = "x86_64-unknown-linux-gnu";
      hash = "sha256-hOK2WoVx0KqoT+H+oVSr2/iO//9k5ZqJCr+x1VSteKE=";
    };
  };
  target = targets.${stdenv.hostPlatform.system};
in
  stdenv.mkDerivation rec {
    pname = "cargo-hawk";
    version = "0.1.18";
    src = fetchurl {
      url = "https://github.com/astral-sh/hawk/releases/download/${version}/cargo-hawk-${target.triple}.tar.gz";
      inherit (target) hash;
    };
    nativeBuildInputs = lib.optional stdenv.hostPlatform.isLinux autoPatchelfHook;
    # libgcc_s for the Linux binaries.
    buildInputs = lib.optional stdenv.hostPlatform.isLinux stdenv.cc.cc.lib;
    autoPatchelfIgnoreMissingDeps = ["librustc_driver-*.so"];
    installPhase = ''
      install -Dm755 -t $out/bin cargo-hawk cargo-hawk-driver cargo-hawk-rustdoc
    '';
    meta = {
      description = "Workspace-aware public API lints for Rust";
      homepage = "https://github.com/astral-sh/hawk";
      license = with lib.licenses; [mit asl20];
      sourceProvenance = [lib.sourceTypes.binaryNativeCode];
      maintainers = [lib.maintainers.akshatagarwl];
      mainProgram = "cargo-hawk";
      platforms = builtins.attrNames targets;
    };
  }
