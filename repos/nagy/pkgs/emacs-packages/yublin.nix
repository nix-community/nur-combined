{
  emacs,
  evil,
  mkEmacsPackage,
  ...
}:
let
  # updated 2026-11-28
  upstream = builtins.getFlake "github:nagy/yublin.el/ccbe464bda709923769e7929bd035d788c22be04";
in
(mkEmacsPackage {
  inherit emacs;
  src = upstream.outPath;
  name = "yublin";
  lastModifiedDate = upstream.lastModifiedDate;
  buildRequires = [ evil ];
}).package
