{ ... }:
{
  sane.programs.sane-private-unlock = {
    suggestedPrograms = [ "systemctl" ];
    sandbox.extraPaths = [ "/run/gocryptfs" ];
    sandbox.whitelistSystemctl = true;
    fs.".profile".symlink.text = ''
      sessionCommands+=('sane-private-unlock')
    '';
  };
}
