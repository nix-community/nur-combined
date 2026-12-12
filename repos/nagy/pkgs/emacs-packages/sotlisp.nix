{
  super,
  pkgs,
  ...
}:
super.sotlisp.overrideAttrs {
  src = pkgs.fetchFromGitHub {
    owner = "nagy";
    repo = "speed-of-thought-lisp";
    rev = "55eb75635490ec89c0903ccc21fd5c37fdb2a8d6";
    hash = "sha256-SZH4foUlazaJwlJAYGJNw2iTTvyQ6nrs1RhxppStILI=";
  };
  preferLocalBuild = true;
  allowSubstitutes = false;
}
