{ lib
, pkgs
, fetchFromGitHub
, python312Packages
, SDL2
, steamcmd
, pkgsCross
}:


let 
  truckersmp-cli = python312Packages.buildPythonApplication{

  pname = "truckersmp-cli";
  version = "0.11.0";
  pyproject = true;
  build-system = [ python312Packages.setuptools ];

  src = fetchFromGitHub {
    repo = "truckersmp-cli";
    owner = "truckersmp-cli";
    rev = "d40298fb793fcff6beb4322251c06a2be1e1d97f";
    sha256 = "sha256-7dnXO+Ffq6C4tvm4P3u3oFt4zAzs8u8kBDIqBdlWSeA=";
  };

  postPatch = ''
    substituteInPlace truckersmp_cli/variables.py --replace \
      'libSDL2-2.0.so.0' '${SDL2}/lib/libSDL2.so'

    substituteInPlace truckersmp_cli/steamcmd.py --replace \
      'steamcmd_path = os.path.join(Dir.steamcmddir, "steamcmd.sh")' \
      'steamcmd_path = "${placeholder "out"}/bin/steamcmd"'

    substituteInPlace truckersmp_cli/utils.py --replace \
      '"""Download files."""' 'print(files_to_download)'

    substituteInPlace truckersmp_cli/utils.py --replace \
      '[(newpath, dest, md5), ]' \
      '[(newpath, dest["abspath"], md5), ]'
    
    ${pkgsCross.mingwW64.buildPackages.gcc}/bin/x86_64-w64-mingw32-gcc truckersmp-cli.c -o truckersmp_cli/truckersmp-cli.exe
  '';

  nativeBuildInputs = [
    pkgs.makeWrapper
    pkgsCross.mingwW64.buildPackages.gcc
  ];

  buildInputs = [ SDL2 steamcmd ];

  propagatedBuildInputs = with python312Packages; [ vdf ];

  postInstall = ''
    makeWrapper ${steamcmd}/bin/steamcmd "$out/bin/steamcmd" \
      --prefix PATH : ${pkgs.findutils}/bin \
      --run 'if [ -z "$HOME" ]; then while IFS=: read -r _ _ uid _ _ home _; do if [ "$uid" = "$UID" ]; then HOME="$home"; break; fi; done < /etc/passwd; if [ -z "$HOME" ]; then echo "Unable to determine the user home directory." >&2; exit 1; fi; export HOME; fi'
  '';

  };
in 
  pkgs.buildFHSEnv {
    pname = "truckersmp-cli";
    version = "0.11.0";
    targetPkgs = pkgs: [ truckersmp-cli pkgs.findutils ];
    runScript = "truckersmp-cli";

    meta = {
      description = "A simple launcher for TruckersMP to play ATS or ETS2 in multiplayer.";
      homepage = "https://github.com/truckersmp-cli/truckersmp-cli";
      license = lib.licenses.mit;
  };
}