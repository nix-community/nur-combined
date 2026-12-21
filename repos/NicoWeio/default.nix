{ pkgs }:
let
  pythonPackages = pkgs.python314Packages;
  healpy = pythonPackages.callPackage ./jammy-flows/healpy.nix { };
  mhealpy = pythonPackages.callPackage ./jammy-flows/mhealpy.nix { inherit healpy; };
  proposal = pkgs.callPackage ./proposal {
    python = pkgs.python3;
    pybind11 = pkgs.python3Packages.pybind11;
  };
in
{
  captivePortalAutoLogin = pkgs.callPackage ./captive-portal-auto-login { };
  crpropa = pkgs.callPackage ./crpropa {
    python = pkgs.python312;
    numpy = pkgs.python312Packages.numpy;
  };
  jammy-flows = pythonPackages.callPackage ./jammy-flows { inherit mhealpy; };
  matterport-dl = pkgs.callPackage ./matterport-dl { };
  prometheus = pkgs.callPackage ./prometheus {
    python = pkgs.python3;
    inherit proposal;
  };
  inherit proposal;
  radiopropa = pkgs.callPackage ./radiopropa {
    python = pkgs.python312;
    numpy = pkgs.python312Packages.numpy;
  };
  rainlendar2 = pkgs.callPackage ./rainlendar2 { };
}
