{
  lib,
  rustPlatform,
  fetchFromGitHub,
  llvmPackages,
  nix-update-script,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "bald-unwrapped";
  version = "1.0.1";
  src = fetchFromGitHub {
    owner = "kevinheavey";
    repo = "bald";
    tag = "v${finalAttrs.version}";
    hash = "sha256-BXS4JcXGGmA37QLnVcUUM4SOORWAVUMxcQ+Cg9hTHtc=";
  };

  cargoHash = "sha256-RGErHS6mF1wQMQXCVgaCZ4OS/PUMkELbKB4fJ+m1SIo=";

  nativeBuildInputs = [ llvmPackages.llvm.dev ];

  cargoBuildFlags = [
    "-p"
    "bald"
  ];

  __structuredAttrs = true;
  doCheck = false;

  postInstall = ''
    ln -s $out/bin/bald $out/bin/ld.bfd
  '';

  passthru.updateScript = nix-update-script { extraArgs = [ "--use-github-releases" ]; };

  meta = {
    description = "Fast linker for ELF, Mach-O, PE/COFF, and WebAssembly";
    homepage = "https://github.com/kevinheavey/bald";
    license = lib.licenses.mit;
    mainProgram = "bald";
    maintainers = with lib.maintainers; [ ccicnce113424 ];
    platforms = lib.platforms.unix;
  };
})
