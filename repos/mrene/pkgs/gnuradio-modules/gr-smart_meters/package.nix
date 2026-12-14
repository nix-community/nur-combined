{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  pkg-config,
  gnuradio-boost181,
  spdlog,
  gmp,
  mpir,
  boost181,
  volk,
  gr-pdu_utils,
  gr-sandia_utils,
  gr-timing_utils,
  gr-fhss_utils,
  gr-smart_meters,
  gr-fosphor,
  nix-update-script,
}:

let
  gnuradio = gnuradio-boost181;
in
stdenv.mkDerivation rec {
  pname = "gr-smart-meters";
  version = "0-unstable-2026-11-28";

  src = fetchFromGitHub {
    owner = "BitBangingBytes";
    repo = "gr-smart_meters";
    rev = "3559184bce7ddb57f3976a4b703f12c485f0c372";
    hash = "sha256-i+QMhA09voAwnE1MMRIERcL1Y9RNPTGctpkPaBR8pcA=";
  };

  nativeBuildInputs = [
    cmake
    pkg-config
  ];

  buildInputs = [
    gnuradio
    spdlog
    gmp
    mpir
    boost181
    volk
    gnuradio.python.pkgs.pybind11
    gnuradio.python.pkgs.numpy
    gr-sandia_utils
    gr-pdu_utils
    gr-timing_utils
    gr-fhss_utils
  ];

  passthru =
    let
      gnuradioPackages = {
        inherit
          gr-pdu_utils
          gr-sandia_utils
          gr-timing_utils
          gr-fhss_utils
          gr-smart_meters
          gr-fosphor
          ;
      };
      gr =
        (gnuradio.override {
          extraPackages = builtins.attrValues gnuradioPackages;
          extraPythonPackages = with gnuradio.python.pkgs; [
            soapysdr
            simplekml
            (callPackage ../../python-packages/gmplot/package.nix { })
          ];
        })
        // {
          pkgs = gnuradio.pkgs.overrideScope (final: prev: gnuradioPackages);
        };
    in
    {
      gnuradio = gr;
      updateScript = nix-update-script { extraArgs = [ "--version=branch" ]; };
    };

  meta = with lib; {
    description = "";
    homepage = "https://github.com/BitBangingBytes/gr-smart_meters.git";
    license = licenses.gpl3Only;
    maintainers = with maintainers; [ ];
    mainProgram = "gr-smart-meters";
    platforms = platforms.unix;
  };
}
