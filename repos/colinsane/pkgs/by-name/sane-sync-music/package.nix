{
  ffmpeg,
  python3,
  sox_ng,
  static-nix-shell,
}:
static-nix-shell.mkPython3 {
  pname = "sane-sync-music";
  srcRoot = ./.;
  packages = {
    inherit
      ffmpeg
      sox_ng
      ;
    "python3.pkgs.unidecode" = python3.pkgs.unidecode;
  };
}
