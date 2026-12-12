{
  super,
  pkgs,
  ...
}:
super.memoize.overrideAttrs {
  src = pkgs.fetchFromGitHub {
    owner = "nagy";
    repo = "emacs-memoize";
    rev = "985e95846b3442d0a9e87eeff2d8259ccaf0598f";
    hash = "sha256-EYq/3EPHvQSzdZ79eXONsyTcapr2CAQ6c14kHr5ug90=";
  };
  preferLocalBuild = true;
  allowSubstitutes = false;
}
