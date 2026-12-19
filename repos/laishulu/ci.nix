# This file provides all the buildable and cacheable packages and
# package outputs in your package set. These are what gets built by CI,
# so if you correctly mark packages as
#
# - broken (using `meta.broken`),
# - unfree (using `meta.license.free`), and
# - locally built (using `preferLocalBuild`)
#
# then your CI will be able to build and cache only those packages for
# which this is possible.

{ pkgs ? import <nixpkgs> { } }:

with builtins;
let
  # Metadata attributes are not packages.  The list lives in specialAttrs.nix so
  # that this file, the overlay and default.nix cannot drift apart.
  specialAttrs = import ./specialAttrs.nix;
  isReserved = n: elem n specialAttrs;
  isDerivation = p: isAttrs p && p ? type && p.type == "derivation";
  isBuildable = p: let
    licenseFromMeta = p.meta.license or [];
    licenseList = if builtins.isList licenseFromMeta then licenseFromMeta else [licenseFromMeta];
  in !(p.meta.broken or false) && builtins.all (license: license.free or true) licenseList;
  isCacheable = p: !(p.preferLocalBuild or false);
  shouldRecurseForDerivations = p: isAttrs p && p.recurseForDerivations or false;

  nameValuePair = n: v: { name = n; value = v; };

  concatMap = builtins.concatMap or (f: xs: concatLists (map f xs));

  flattenPkgs = s:
    let
      f = p:
        if shouldRecurseForDerivations p then flattenPkgs p
        else if isDerivation p then [ p ]
        else [ ];
    in
    concatMap f (attrValues s);

  outputsOf = p: map (o: p.${o}) p.outputs;

  nurAttrs = import ./default.nix { inherit pkgs; };

  # A single attribute that fails to evaluate -- a package for another platform,
  # a channel that moved an attribute name -- must not take the whole CI job
  # down.  It is reported as absent and the rest is still built and cached.
  # Unfree packages do evaluate to a derivation (with `meta.available = false`)
  # and are filtered by `isBuildable` below.
  packageOf = n:
    let
      evaluated = tryEval nurAttrs.${n};
    in
    if evaluated.success then evaluated.value else null;

  nurPkgs =
    flattenPkgs
      (listToAttrs
        (map (n: nameValuePair n (packageOf n))
          (filter (n: !isReserved n)
            (attrNames nurAttrs))));

in
rec {
  buildPkgs = filter isBuildable nurPkgs;
  cachePkgs = filter isCacheable buildPkgs;

  buildOutputs = concatMap outputsOf buildPkgs;
  cacheOutputs = concatMap outputsOf cachePkgs;
}
