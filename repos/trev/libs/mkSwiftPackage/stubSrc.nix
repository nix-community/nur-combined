# A copy of the source with only the manifests (Package.swift and its
# Package@swift-*.swift variants, of the package and local packages) and module
# maps (for system library targets). Directories without them are left out, so
# the result only changes when those files change, not when any other source
# file does. ./stubs.sh writes the targets' stubs at build time, as reading the
# manifests needs swift.
#
# Package.resolved is left out too, as `resolved` can replace it. It's added
# by the artifacts derivation.
{
  lib,
}:

{
  src,
  # the name of the unpacked directory, which has to be the same as the
  # package's: SwiftPM records absolute paths
  name,
}:

let
  # In read-only evaluation (e.g. `nix flake check --no-build`), a path's store
  # path isn't created, so reading through "${src}" fails unless it's already in
  # the store. Paths are read directly instead, and sources from lib.sources or
  # lib.fileset from their original path, applying their filter.
  source =
    if lib.isPath src then
      {
        root = src;
        filter = _: _: true;
      }
    else if lib.isAttrs src && src ? _isLibCleanSourceWith && lib.isPath src.origSrc then
      {
        root = src.origSrc;
        inherit (src) filter;
      }
    else
      {
        root = "${src}";
        filter = _: _: true;
      };

  isManifest =
    file: builtins.match "Package(@swift-.*)?\\.swift" file != null || lib.hasSuffix ".modulemap" file;

  # build outputs and SwiftPM's checkouts, if they're in the source
  ignored = [
    ".build"
    ".swiftpm"
    "Packages"
  ];

  keep =
    path: type:
    source.filter path type
    && (
      if type == "directory" then hasManifest path else type != "symlink" && isManifest (baseNameOf path)
    );

  hasManifest =
    dir:
    !lib.elem (baseNameOf dir) ignored
    && lib.any (entry: keep "${dir}/${entry.name}" entry.value) (
      lib.attrsToList (builtins.readDir dir)
    );
in
builtins.path {
  inherit name;
  path = source.root;
  filter = keep;
}
