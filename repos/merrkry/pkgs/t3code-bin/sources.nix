{ fetchurl }:

let
  mkSources =
    {
      version,
      cliHash,
      desktopHash,
      desktopFile,
    }:
    {
      cli = {
        inherit version;
        src = fetchurl {
          url = "https://github.com/pingdotgg/t3code/releases/download/v${version}/t3-${version}-linux-x64.tar.gz";
          hash = cliHash;
        };
      };

      desktop = {
        inherit version;
        src = fetchurl {
          url = "https://github.com/pingdotgg/t3code/releases/download/v${version}/${desktopFile}";
          hash = desktopHash;
        };
      };
    };
in
{
  stable = mkSources {
    version = "0.1.18";
    desktopFile = "T3-Code-x86_64.AppImage";
    cliHash = "sha256-8OEXyh/ZMZphYdtDL5nbf1HvJtWeHv213TAB6rl/dbI=";
    desktopHash = "sha256-djVZzTKDLRtku+Kf7s/ayzAKS8UbGieU4XfEWPHB9ow=";
  };

  nightly = mkSources {
    version = "0.1.19-nightly.20270102.7157";
    desktopFile = "T3-Code-Nightly-x86_64.AppImage";
    cliHash = "sha256-g/M+EO8rypru9F3GbSG1Ii3NWzgFwUKPf+eFyb8Ijas=";
    desktopHash = "sha256-tdWJ4dg8NV/c7WCRq01cVZWbV2Z0yO7t0SchFEfzXPk=";
  };
}
