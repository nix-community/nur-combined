{
  emacs,
  evil,
  mkEmacsPackage,
  ...
}:
let
  upstream = builtins.getFlake "github:nagy/yublin.el/ccbe464bda709923769e7929bd035d788c22be04";
in
(mkEmacsPackage {
  inherit emacs;
  src = upstream.outPath;
  name = "yublin";
  lastModifiedDate = upstream.lastModifiedDate;
  buildRequires = [ evil ];
}).package
