{ ... }:

{
  nurPackage =
    pkgs: name: pkgs.nur.repos.ilkecan.${name} or (import ../packages.nix { inherit pkgs; }).${name};
}
