{
  pkgs,
  emacs,
  list-mode,
  ...
}:
(
  (builtins.getFlake "github:nagy/emacs-pictl/0722606da3eb3769c0f3181c381251354c2f7f1c")
  .packages.${pkgs.stdenv.hostPlatform.system}.default.override
    {
      inherit emacs;
    }
).overrideAttrs
  {
    packageRequires = [ list-mode ];
  }
