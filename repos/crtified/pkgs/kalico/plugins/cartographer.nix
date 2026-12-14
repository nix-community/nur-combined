{ lib
, stdenv
, python3
, fetchFromGitHub
, git
}:

let
  inherit (import ./builders.nix { inherit lib stdenv python3 git; }) sp mkPythonPlugin;

  version = "1.11.0";
in
mkPythonPlugin {
  pname = "kalico-plugin-cartographer";
  inherit version;

  src = fetchFromGitHub {
    owner = "Cartographer3D";
    repo = "cartographer3d-plugin";
    rev = "v${version}";
    hash = "sha256-1XZDAPLjYGAtYaLTv/JBLZJH2rcGqObOAFwRuWX28es=";
  };

  nativeBuildInputs = with python3.pkgs; [
    hatchling
    hatch-vcs
  ];

  # scipy is optional upstream, but without it TEMPERATURE_CALIBRATE and
  # smooth (RBF-interpolated) bed meshes are unavailable.
  propagatedBuildInputs = with python3.pkgs; [
    typing-extensions
    numpy
    scipy
  ];

  # Upstream's scripts/install.sh writes this scaffolding into
  # klippy/plugins/ (or klippy/extras/ on plain Klipper).
  postInstall = ''
    mkdir -p $out/${sp}/klippy/plugins
    echo "from cartographer.extra import *" > $out/${sp}/klippy/plugins/cartographer.py
  '';

  description = "Cartographer3D eddy-current probe plugin for Klipper and Kalico";

  longDescription = ''
    The official Cartographer3D plugin: contactless scanning, contact probing,
    bed mesh calibration, temperature compensation and G-code macros.

    On Kalico with the central probe registry (v2026.10.00 and newer),
    Cartographer registers as `cartographer`. With `register_as_probe: true`
    (the default) it becomes the default probe; set it to `false` to register
    it as named-only. Select it explicitly with:

      PROBE PROBE=cartographer
      BED_MESH_CALIBRATE PROBE=cartographer METHOD=scan
  '';
}
