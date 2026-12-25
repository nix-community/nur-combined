{ ... }:
{
  sane.programs.nix-check-deps = {
    sandbox.whitelistPwd = true;
    sandbox.net = "all";
    sandbox.extraPaths = [
      "/nix/var"
    ];
  };
}
