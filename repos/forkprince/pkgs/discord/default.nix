# pname = "discord";
# description = "deprecated, use discord from nixpkgs 26.11 or unstable instead";
# homepage = "https://discordapp.com/";
{
  pname ? "discord",
  ...
}:
throw ''
  ${pname} is deprecated and has been removed from this repository.

  Use ${pname} from nixpkgs (26.11 or unstable) instead: pkgs.${pname}
''
