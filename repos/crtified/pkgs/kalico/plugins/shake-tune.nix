{ lib
, stdenv
, python3
, fetchFromGitHub
, git
}:

let
  inherit (import ./builders.nix { inherit lib stdenv python3 git; }) mkPlugin;
in
mkPlugin {
  pname = "kalico-plugin-shake-tune";
  version = "6.0.0";

  src = fetchFromGitHub {
    owner = "Frix-x";
    repo = "klippain-shaketune";
    rev = "354ee4be6db218715239f7b9411c2c37fdea23dd";
    hash = "sha256-ztgLp8PUJafUBt/PdlGj5x7ER5vxw4uIfh3/3Cbl8Ps=";
  };

  description = "Klipper Shake&Tune: Input shaper calibration and visualization for 3D printers";

  longDescription = ''
    Shake&Tune is a Klipper plugin from the Klippain ecosystem that creates insightful
    visualizations to help troubleshoot mechanical problems and calibrate input shaper
    filters. It works with any Klipper machine equipped with an accelerometer.

    Features:
    - Real-time accelerometer data collection
    - Frequency response analysis and visualization
    - Input shaper filter calibration
    - Vibration profile generation
    - Macro integration for web UI
  '';

  license = lib.licenses.gpl3Only;

  # Additional Python dependencies that shake-tune requires
  propagatedBuildInputs = with python3.pkgs; [
    matplotlib
    gitpython
    zstandard
  ];
}
