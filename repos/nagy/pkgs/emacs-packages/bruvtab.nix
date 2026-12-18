{
  emacs,
  lib,
  mkEmacsPackage,
  pkgs,
  ...
}:
let
  # updated 2026-12-02
  upstream = builtins.getFlake "github:nagy/emacs-bruvtab/6baebf55bc2080e7b55d76d27c1ead1d546e0e45";
  # `bruvtab' is not a nixpkgs attribute, so the CLI cannot be a
  # `;; NIX-EMACS-PROGRAM:' annotation; pin its store path here instead.  Same
  # pin as modules/firefox.nix.
  cli =
    (builtins.getFlake "github:pschmitt/bruvtab/98d9d15ba92e1ba84bf47eaa7230423ac3ae3782")
    .packages.${pkgs.stdenv.hostPlatform.system}.bruvtab;
in
(mkEmacsPackage {
  inherit emacs;
  src = upstream.outPath;
  name = "bruvtab";
  lastModifiedDate = upstream.lastModifiedDate;
  postPatch = ''
    substituteInPlace bruvtab.el \
      --replace-fail 'bruvtab-program "bruvtab"' \
      'bruvtab-program "${lib.getExe' cli "bruvtab"}"'
  '';
}).package
