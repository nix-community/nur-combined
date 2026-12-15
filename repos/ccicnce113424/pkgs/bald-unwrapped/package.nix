{
  lib,
  rustPlatform,
  fetchFromGitHub,
  llvmPackages,
  nix-update-script,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "bald-unwrapped";
  version = "1.1.0";
  src = fetchFromGitHub {
    owner = "kevinheavey";
    repo = "bald";
    tag = "v${finalAttrs.version}";
    hash = "sha256-7zlQ/iJN14VYiC5rBHlQwnzTzozH8QlJZ9O3P+4mMvI=";
  };

  cargoHash = "sha256-nPfL+F8t9KNKSPqUcZyeCtf8u3hShy5Gu/U0WSAUvVY=";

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
