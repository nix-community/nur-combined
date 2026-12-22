{
  fetchFromGitHub,
  lib,
  nix-update-script,
  rustPlatform,

  aws-lc,
  cmake,
  perl,
  pkg-config,
  zstd,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "maki";
  version = "0.8.2";
  src = fetchFromGitHub {
    owner = "tontinton";
    repo = "maki";
    rev = "v${finalAttrs.version}";
    hash = "sha256-59EwRvtncYWp6+Nrx8SmRIeQkObythKeyNqMwZQ1Evs=";
  };

  cargoHash = "sha256-+xSCB/E2GU1NodPmS6bwlKT2a3fuyubAoYMAqV4SsEI=";

  nativeBuildInputs = [
    cmake
    perl
    pkg-config
  ];

  dontUseCmakeConfigure = true;

  buildInputs = [
    aws-lc
    zstd
  ];

  passthru.updateScript = nix-update-script { };

  checkFlags = [ "--skip=cmd::tui::tests" ];

  meta = {
    description = "Efficient AI coding agent extendable by neovim-like Lua plugins";
    homepage = "https://maki.sh";
    license = lib.licenses.mit;
    platforms = lib.platforms.unix;
    mainProgram = "maki";
    maintainers = [ lib.maintainers.bandithedoge ];
  };
})
