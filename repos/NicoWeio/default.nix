{ pkgs }:
let
  pythonPackages = pkgs.python314Packages;
  healpy = pythonPackages.callPackage ./jammy-flows/healpy.nix { };
  mhealpy = pythonPackages.callPackage ./jammy-flows/mhealpy.nix { inherit healpy; };
in
{
  crpropa = pkgs.callPackage ./crpropa {
    python = pkgs.python312;
    numpy = pkgs.python312Packages.numpy;
  };
  jammy-flows = pythonPackages.callPackage ./jammy-flows { inherit mhealpy; };
  prometheus = pkgs.callPackage ./prometheus {
    python = pkgs.python314;
    proposal = pkgs.callPackage ./proposal {
      python = pkgs.python314;
      pybind11 = pythonPackages.pybind11;
    };
  };
  proposal = pkgs.callPackage ./proposal {
    python = pkgs.python312;
    pybind11 = pkgs.python312Packages.pybind11;
  };
  radiopropa = pkgs.callPackage ./radiopropa {
    python = pkgs.python312;
    numpy = pkgs.python312Packages.numpy;
  };
  rainlendar2 = pkgs.callPackage ./rainlendar2 { };
}
