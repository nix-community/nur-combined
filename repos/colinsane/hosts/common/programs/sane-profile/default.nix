{ ... }:
{
  sane.programs.sane-profile.sandbox = {
    # should maybe be unconfined instead, since it runs a user program?
    autodetectCliPaths = "existing";
    extraPaths = [
      "/tmp"
    ];
  };
}
