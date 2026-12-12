{
  pkgs,
  emacs,
  ...
}:
(builtins.getFlake "github:nagy/emacs-list-mode/3e5017810cf5035ab7732af7dbcfc57f7d64c0c5")
.packages.${pkgs.stdenv.hostPlatform.system}.default.override
  {
    inherit emacs;
  }
