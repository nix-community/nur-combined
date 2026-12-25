{ ... }:
{
  sane.programs.sshpass = {
    sandbox.autodetectCliPaths = "existingFile"; # for `sshpass -f <path/to/password/file>`
  };
}
