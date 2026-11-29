{ ... }:
{
  sane.programs.sane-dev-cargo-loop = {
    sandbox.net = "clearnet";
    sandbox.whitelistPwd = true;
    sandbox.extraHomePaths = [
      # a build script can do a lot... but a well-written one will be confined
      # to XDG dirs and the local dir, and maybe the internet for fetching dependencies.
      ".cache"
      ".config"
      ".local"
    ];
  };
}
