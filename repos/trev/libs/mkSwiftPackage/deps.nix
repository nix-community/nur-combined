# The dependencies pinned in Package.resolved, laid out like fetchSwiftPMDeps'
# output for swiftpmUnpackHook: Packages/<name> and a workspace-state.json that
# marks them as edited, so SwiftPM doesn't fetch them.
#
# Package.resolved has no content hashes, but it pins every dependency to a git
# commit, which builtins.fetchGit can fetch in pure evaluation. Only that commit
# is fetched (`shallow`), not the whole repository.
{
  lib,
  runCommandLocal,
}:

{
  pname,
  resolved,
}:
let
  lock = lib.importJSON resolved;

  # version 1 has another schema for the pins, converted like
  # prefetch-swiftpm-deps does. Versions 2 and 3 have the same pins
  pins =
    if lock.version == 1 then
      map (pin: {
        identity = pin.package;
        kind = "remoteSourceControl";
        location = pin.repositoryURL;
        inherit (pin) state;
      }) lock.object.pins
    else
      lock.pins or [ ];

  # the directory in Packages, the repository's name. The identity in
  # workspace-state.json uses it too, like fetchSwiftPMDeps
  nameOf = pin: lib.last (lib.splitString "/" (lib.removeSuffix ".git" pin.location));

  # binary targets (XCFrameworks and artifact bundles) are downloaded with the
  # checksum in the manifest, which isn't in Package.resolved. Checked like
  # prefetch-swiftpm-deps, in every manifest (Package@swift-6.0.swift too)
  hasBinaryTarget =
    source:
    lib.any (file: lib.hasInfix "binaryTarget" (builtins.readFile "${source}/${file}")) (
      lib.filter (file: builtins.match "Package(@swift-.*)?\\.swift" file != null) (
        lib.attrNames (builtins.readDir source)
      )
    );

  fetchPin =
    pin:
    let
      source = builtins.fetchGit {
        url = pin.location;
        rev = pin.state.revision;
        shallow = true;
        submodules = true;
      };
    in
    assert lib.assertMsg (
      pin.kind == "remoteSourceControl"
    ) "mkSwiftPackage: only git dependencies are supported, ${pin.identity} is ${pin.kind}";
    if hasBinaryTarget source then
      throw "mkSwiftPackage: ${pin.identity} has a binary target, which needs swiftpmDepsHash"
    else
      source;

  ref = pin: {
    identity = nameOf pin;
    inherit (pin) kind location;
    name = pin.identity;
  };

  workspaceState = {
    object = {
      artifacts = [ ];
      dependencies = map (pin: {
        basedOn = {
          basedOn = null;
          packageRef = ref pin;
          state = {
            checkoutState = pin.state;
            name = "sourceControlCheckout";
          };
          subpath = nameOf pin;
        };
        packageRef = ref pin;
        state = {
          name = "edited";
          path = null;
        };
        subpath = nameOf pin;
      }) pins;
      prebuilts = [ ];
    };
    version = 7;
  };

  names = map nameOf pins;
in
assert lib.assertMsg (lib.allUnique names)
  "mkSwiftPackage: dependencies with the same repository name aren't supported: ${toString names}";
runCommandLocal "${pname}-swiftpm-deps"
  {
    workspaceState = builtins.toJSON workspaceState;
    passAsFile = [ "workspaceState" ];
  }
  ''
    mkdir -p $out/Packages
    cp "$workspaceStatePath" $out/workspace-state.json
    ${lib.concatMapStrings (
      pin: "ln -s ${lib.escapeShellArg (fetchPin pin)} $out/Packages/${lib.escapeShellArg (nameOf pin)}\n"
    ) pins}
  ''
