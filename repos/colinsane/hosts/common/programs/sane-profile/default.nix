{ ... }:
{
  sane.programs.sane-profile = {
    # should maybe be unconfined instead, since it runs a user program?
    sandbox.autodetectCliPaths = "existing";
    sandbox.extraPaths = [
      "/tmp"
    ];
  };
}
