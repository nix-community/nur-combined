{ nu_scripts, fetchFromGitHub }:
nu_scripts.overrideAttrs (
  final: prev: {
    version = "0-unstable-2026-12-21";
    src = fetchFromGitHub {
      owner = "nushell";
      repo = "nu_scripts";
      rev = "bee74df1f63b6914d94d487688b2594c74c043cb";
      hash = "sha256-xe+CV+URpVE5qSu+3C/9lT3yr1wLidFc2Fh52ycgQt8=";
    };
  }
)
