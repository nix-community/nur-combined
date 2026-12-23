{
  includeFlakePackages ? false,
  system ? builtins.currentSystem,
  pkgs ? import <nixpkgs> { inherit system; },
}:
let
  libs = import ../libs { inherit system pkgs; };
in
{
  benchstat = pkgs.callPackage ./benchstat { };
  blood = pkgs.callPackage ./blood { };
  bumper = pkgs.callPackage ./bumper { };
  bwrap-apprun = pkgs.pkgsStatic.callPackage ./bwrap-apprun { };
  catppuccin-gtk = pkgs.callPackage ./catppuccin-gtk { };
  catppuccin-zen-browser = pkgs.callPackage ./catppuccin-zen-browser { };
  chrome-devtools-mcp = pkgs.callPackage ./chrome-devtools-mcp { };
  cliproxyapi = pkgs.callPackage ./cliproxyapi { };
  duckdb = pkgs.callPackage ./duckdb { };
  fetch-hash = pkgs.callPackage ./fetch-hash { };
  fix-hash = pkgs.callPackage ./fix-hash { };
  flake-release = pkgs.callPackage ./flake-release { };
  gleescript = pkgs.callPackage ./gleescript { inherit (libs) mkGleamPackage; };
  go-latest = pkgs.callPackage ./go { };
  go-over = pkgs.callPackage ./go-over { inherit (libs) mkGleamPackage; };
  go_1_26-latest = pkgs.callPackage ./go/1.26.nix { };
  go_1_27-latest = pkgs.callPackage ./go/1.27.nix { };
  helium = pkgs.callPackage ./helium { };
  igsc = pkgs.callPackage ./igsc { };
  kotlin-lsp = pkgs.callPackage ./kotlin-lsp { };
  libvmaf-latest = pkgs.callPackage ./libvmaf { };
  libwtf = pkgs.callPackage ./libwtf { };
  niks3-latest = pkgs.callPackage ./niks3 { };
  nix-scan = pkgs.callPackage ./nix-scan { };
  opengrep = pkgs.callPackage ./opengrep { };
  paper-mono = pkgs.callPackage ./paper-mono { };
  pnpm-latest = pkgs.callPackage ./pnpm { };
  protoc-gen-connect-openapi = pkgs.callPackage ./protoc-gen-connect-openapi { };
  pysentry = pkgs.callPackage ./pysentry { };
  qsvenc = pkgs.callPackage ./qsvenc { };
  renovate = pkgs.callPackage ./renovate { };
  t3code = pkgs.callPackage ./t3code { };
  type2-runtime = pkgs.pkgsStatic.callPackage ./type2-runtime { inherit (pkgs) nix-update-script; };
  xdg-desktop-portal-hyprland = pkgs.callPackage ./xdg-desktop-portal-hyprland { };
  xdg-desktop-portal-luminous = pkgs.callPackage ./xdg-desktop-portal-luminous { };
  zed-blood = pkgs.callPackage ./zed-blood { };
  zig-protobuf = pkgs.callPackage ./zig-protobuf { zig = pkgs.zig_0_17; };
}
// import ./beam.nix { inherit (pkgs) beamPackages; }
// (
  if includeFlakePackages then
    import ./get-flake.nix {
      inherit system pkgs;
      inherit (libs) getForgejoFlake;
    }
  else
    { }
)
// import ./python.nix { pythonPackages = pkgs.python3Packages; }
