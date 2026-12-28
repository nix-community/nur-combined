# Wraps nixpkgs' buildNimPackage, whose nim_builder builds the `bin` programs of
# the .nimble file with `nim compile`, and runs tests/t*.nim with `nim r` in the
# check phase. `nimbleDeps` is built from nimble.lock (read from the source, or
# `lock`), so neither a hash nor nim_lk's lock.json is needed.
#
# Every package in nimble.lock, including the ones only tasks require, is
# fetched at its locked commit with builtins.fetchGit during evaluation (see
# ./deps.nix). The dependency derivation is named without the version, and only
# changes with the lock. The configure phase adds a path switch for each one to
# config.nims, so every `nim` command in the build finds them, including in
# checks built from the package. Without nimble.lock (no dependencies),
# `nimbleDeps` is null.
#
# nixpkgs' nimOverrides are applied for the locked packages they name, which
# adds the C libraries some of them need, as buildNimPackage does for the
# packages in lock.json. `-d:NimblePkgVersion` is set to the version, as nimble
# does.
{
  buildNimPackage,
  callPackage,
  lib,
  nimOverrides,
}:

let
  mkNimbleDeps = callPackage ./deps.nix { };

  asFunc = x: if lib.isFunction x then x else (_: x);

  # path of a file relative to the unpacked source, inside `src`
  srcPath =
    {
      src,
      sourceRoot ? null,
    }:
    file:
    lib.concatStringsSep "/" (
      [ "${src}" ]
      ++ lib.optionals (sourceRoot != null) (lib.drop 1 (lib.splitString "/" sourceRoot))
      ++ [ file ]
    );

  # what nimOverrides read from a lock.json entry
  lockAttrsOf = name: package: {
    method = package.downloadMethod;
    inherit (package) url;
    rev = package.vcsRevision;
    packages = [ name ];
  };
in

args:
buildNimPackage (
  finalAttrs: baseAttrs:
  let
    attrs = asFunc (asFunc args finalAttrs) baseAttrs;

    pname = attrs.pname or (lib.getName attrs.name);

    # path to nimble.lock, to read it from somewhere other than the source
    lock =
      attrs.lock or (srcPath {
        inherit (attrs) src;
        sourceRoot = attrs.sourceRoot or null;
      } "nimble.lock");

    nimbleDeps =
      attrs.nimbleDeps or (
        if attrs ? lock || builtins.pathExists lock then mkNimbleDeps { inherit pname lock; } else null
      );

    packages = if nimbleDeps == null then { } else nimbleDeps.packages;

    overridden = lib.foldl' (
      prev: name:
      if nimOverrides ? ${name} then
        prev // nimOverrides.${name} (lockAttrsOf name packages.${name}) prev
      else
        prev
    ) (removeAttrs attrs [ "lock" ]) (lib.attrNames packages);
  in
  overridden
  // {
    inherit nimbleDeps;

    nimFlags =
      lib.optional (attrs ? version) "-d:NimblePkgVersion=${finalAttrs.version}"
      ++ overridden.nimFlags or [ ];

    postConfigure =
      lib.optionalString (nimbleDeps != null) ''
        cat "$nimbleDeps/paths.nims" >> config.nims
      ''
      + overridden.postConfigure or "";
  }
)
