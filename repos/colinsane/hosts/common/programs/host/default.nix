{ ... }:
{
  sane.programs.host = {
    sandbox.net = "all"; # technically, only needs to contact localhost's DNS server
  };
}
