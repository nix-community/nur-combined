# Pinned rev instead of a flake input; a locked flake reference is pure-eval safe.
{
  pkgs,
  emacs,
  ...
}:
(builtins.getFlake "github:nagy/yublin.el/ccbe464bda709923769e7929bd035d788c22be04")
.packages.${pkgs.stdenv.hostPlatform.system}.default.override
  {
    inherit emacs;
  }
