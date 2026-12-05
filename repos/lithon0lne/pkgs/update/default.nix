{
  writeShellApplication,
  git,
  nix,
  nix-update,
}:
writeShellApplication {
  name = "update";
  runtimeInputs = [
    git
    nix
    nix-update
  ];
  text = builtins.readFile ./update.sh;
}
