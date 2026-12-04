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
  version = "0.5.1";

  src = fetchFromGitHub {
    owner = "bytecodealliance";
    repo = "weval";
    rev = "v0.5.1";
    hash = "sha256-7cA0W4jVToHjC6BF3ppIl7aCd+B2Y35Wz7CH6+OA05M=";
  };

  nativeBuildInputs = [ pkg-config ];
  buildInputs = [ zstd ];

  cargoHash = "sha256-ULvU1+z1ZMlA2Jzl/kPn5S2NhjlbvM266KYeNvTlF08=";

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
