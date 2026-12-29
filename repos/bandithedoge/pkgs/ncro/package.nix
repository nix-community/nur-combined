{
  clangStdenv,
  fetchFromGitHub,
  lib,
  nix-update-script,
  rustPlatform,

  pkg-config,
  sqlite,
  wild,
  zstd,
}:
rustPlatform.buildRustPackage.override { stdenv = clangStdenv; } (finalAttrs: {
  pname = "ncro";
  version = "2.5.0";
  src = fetchFromGitHub {
    owner = "manic-systems";
    repo = "ncro";
    rev = "v${finalAttrs.version}";
    hash = "sha256-W0ktFQ/i5jd38kFHSy1Q2BlSSnXmc3tKWtcn4OewK/U=";
  };

  cargoHash = "sha256-XJuSiFRarxdog3KXRWmSvjZcBFUjRO1JHjgV6o+Zzfw=";

  nativeBuildInputs = [
    pkg-config
    wild
  ];

  buildInputs = [
    sqlite
    zstd
  ];

  doCheck = false;

  env.RUSTFLAGS = "-Clinker=clang";

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Lightweight HTTP proxy for optimizing Nix cache routes for fast access";
    homepage = "https://github.com/manic-systems/ncro";
    license = lib.licenses.eupl12;
    platforms = lib.platforms.unix;
    mainProgram = "ncro";
    maintainers = [ lib.maintainers.bandithedoge ];
  };
})
