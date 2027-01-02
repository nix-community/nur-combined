# Vendored copy of nix/python-packages.nix from getlinda/linda at
# ca81ee54b4737e2980b9e3a72fbac009a71bd1a2 (see ../package.nix for why this is vendored).
# Verbatim apart from this header.
# Python packages NVDA pins that nixpkgs either lacks or carries at a
# different version, applied as packageOverrides so that every package in the
# set sees the same configobj.
self: super:
{
  brlapi = self.callPackage ./brlapi.nix { };
  configobj = self.callPackage ./configobj.nix { inherit (super) configobj; };
  fast-diff-match-patch = self.callPackage ./fast-diff-match-patch.nix { };
  fuzzysearch = self.callPackage ./fuzzysearch.nix { };
  l2m4m = self.callPackage ./l2m4m.nix { };
  louis = self.callPackage ./louis.nix { };
  markdown-link-attr-modifier = self.callPackage ./markdown-link-attr-modifier.nix { };
  mdx-gh-links = self.callPackage ./mdx-gh-links.nix { };
}
# On 3.15 these packages' tests are not run. filelock's own tests fail there, and
# it comes in only through charset-normalizer's build. The tests of the others
# need much of PyPI, which on 3.15 has to be built, and some of which fails its
# own tests there (zlib-ng crashes). Linda never imports those.
// super.lib.optionalAttrs (super.pythonAtLeast "3.15") (
  super.lib.genAttrs [ "bleak" "dbus-fast" "filelock" "latex2mathml" ] (
    name: super.${name}.overridePythonAttrs { doCheck = false; }
  )
)
