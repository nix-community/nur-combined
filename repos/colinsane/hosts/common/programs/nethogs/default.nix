{ ... }:
{
  sane.programs.nethogs = {
    sandbox.capabilities = [
      "net_admin"
      "net_raw"
    ];
    sandbox.tryKeepUsers = true;
    sandbox.net = "all";
  };
}
