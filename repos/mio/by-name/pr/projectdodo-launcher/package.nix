{ projectdodo }:
# The launcher alone: it prepares the game folder and builds the player from the
# user's own dump at first run (tools/setup_acnh.py). `projectdodo` instead ships
# the player built by Nix, so nothing is compiled at runtime.
projectdodo.override {
  withPlayer = false;
  gameFolder = null;
  baseNsp = null;
  updateNsp = null;
  keys = null;
}
