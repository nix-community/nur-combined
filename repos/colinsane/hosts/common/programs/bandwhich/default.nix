{ ... }:
{
  sane.programs.bandwhich = {
    sandbox.capabilities = [
      # it recommends these caps
      # - new_raw is absolutely required
      # - dac_read_search + sys_ptrace are required to associate traffic with process names
      # - net_admin is... seemingly not actually required for anything?
      "dac_read_search"
      # "net_admin"
      "net_raw"
      "sys_ptrace"
    ];
    sandbox.keepPids = true; # so it can determine process names
    sandbox.tryKeepUsers = true;
    sandbox.net = "all";
  };
}
