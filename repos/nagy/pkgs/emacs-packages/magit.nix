{
  super,
  lib,
  pkgs,
  ...
}:
super.magit.overrideAttrs (
  {
    postPatch ? "",
    ...
  }:
  {
    # needed for magit cherry spinout
    postPatch = postPatch + ''
      substituteInPlace lisp/magit-sequence.el \
        --replace-fail 'magit-perl-executable "perl"' 'magit-perl-executable "${lib.getExe pkgs.perl}"'
    '';
  }
)
