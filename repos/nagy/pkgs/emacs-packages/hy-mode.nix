{
  super,
  pkgs,
  ...
}:
super.hy-mode.overrideAttrs {
  src = pkgs.fetchFromGitHub {
    owner = "nagy";
    repo = "hy-mode";
    rev = "202b05423fe6b520c8c5d5cc1b87134bfd2c89b6";
    hash = "sha256-buDciWz8nbf0a8M2IPUZpbyQPHSugZCYDZqwSKIQqFY=";
  };
  preferLocalBuild = true;
  allowSubstitutes = false;
}
