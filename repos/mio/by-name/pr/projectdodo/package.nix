{
  fetchFromGitHub,
  projectdodo-launcher,
  requireFile,
  # Always built against your own copy of the game: there is no variant without
  # a dump. The base NSP defaults to a fixed-output derivation, which only
  # builds once the file is in the store.
  baseNsp ? requireFile {
    name = "AnimalCrossingv0.nsp";
    hash = "sha256-eQN/g5G7+/fKlyX5KHx5Kirk5vNDZOTgdiWG+f10v5Q=";
    message = ''
      projectdodo is built against your own Animal Crossing: New Horizons base
      NSP. Add it to the Nix store first:

        nix-store --add-fixed sha256 /path/to/AnimalCrossingv0.nsp
    '';
  },
  keys ? fetchFromGitHub {
    owner = "AfterHrs";
    repo = "prodkeys";
    rev = "2992bc31895df705cccd57d820d76527b33a4b8a";
    hash = "sha256-z84ckiBKTNSofs9FbUfRVKNWeEnvFg/yhboeTpVgs+4=";
  },
  updateNsp ? null,
}:
# The launcher plus the player Nix builds, pinned to the dump above: the launcher
# extracts it, prepares the game folder and plays it with the bundled player, so
# nothing is compiled on the player's machine.
projectdodo-launcher.override {
  withPlayer = true;
  game = {
    inherit
      baseNsp
      keys
      updateNsp
      ;
  };
}
