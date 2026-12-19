{
  lib,
  rustPlatform,
  fetchFromGitHub,
  nix-update-script,
  pkg-config,
  zstd,
}:

rustPlatform.buildRustPackage {
  pname = "weval";
  version = "0.5.2";

  src = fetchFromGitHub {
    owner = "bytecodealliance";
    repo = "weval";
    rev = "v0.5.2";
    hash = "sha256-ZyIVdpkipdrWAdq0AdGcfUmvm2LGRngRhCrCj8HEgFM=";
  };

  nativeBuildInputs = [ pkg-config ];
  buildInputs = [ zstd ];

  cargoHash = "sha256-JixJb3wXSgVKfJ+SNTR+inlzjCDWXS6PMUR9Y1jcoeI=";

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "The WebAssembly partial evaluator";
    homepage = "https://github.com/bytecodealliance/weval";
    license = with lib.licenses; [
      asl20
      llvm-exception
    ];
    mainProgram = "weval";
    platforms = lib.platforms.unix;
  };
}
