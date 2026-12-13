{
  emacs,
  evil,
  mkEmacsPackage,
  ...
}:
let
  upstream = builtins.getFlake "github:nagy/crate.el/a24c06daaaa8b59908f86bb36d7fd9a7bf2c36e9";
in
# Built here rather than taken from the flake: the flake's `Package-Requires'
# name its own pinned `list-mode', and a prebuilt package propagates that copy
# beside the one in the merged set, where the older directory then shadows the
# newer.  The house build resolves the header in the merged scope instead, so
# `crate' and the rest of the set share one `list-mode'.
(mkEmacsPackage {
  inherit emacs;
  src = upstream.outPath;
  name = "crate";
  lastModifiedDate = upstream.lastModifiedDate;
  buildRequires = [ evil ];
  # The two companion Nix files are addressed by the installed package, which
  # holds no `nix' directory.
  postPatch = ''
    substituteInPlace crate.el \
      --replace-fail '(defcustom crate-doc-nix-file nil' \
        '(defcustom crate-doc-nix-file "${upstream.outPath}/nix/crate-doc.nix"'
    substituteInPlace crate-tree.el \
      --replace-fail '(defcustom crate-tree-nix-file nil' \
        '(defcustom crate-tree-nix-file "${upstream.outPath}/nix/tree-doc.nix"'
  '';
}).package
