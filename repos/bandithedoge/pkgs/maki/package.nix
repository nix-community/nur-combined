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
  writableTmpDirAsHomeHook,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "maki";
  version = "0.8.3";
  src = fetchFromGitHub {
    owner = "tontinton";
    repo = "maki";
    rev = "v${finalAttrs.version}";
    hash = "sha256-XdIMnGp9QJDPXyKjzxdaKPBIJCWmj2P90MdvjM02knE=";
  };

  cargoHash = "sha256-KBgRS70sL0gACnl8+7+D2+AEVdVbnS9hWTFBWbvl6wQ=";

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

  useNextest = true;

  meta = {
    description = "Efficient AI coding agent extendable by neovim-like Lua plugins";
    homepage = "https://maki.sh";
    license = lib.licenses.mit;
    platforms = lib.platforms.unix;
    mainProgram = "maki";
    maintainers = [ lib.maintainers.bandithedoge ];
  };
})
