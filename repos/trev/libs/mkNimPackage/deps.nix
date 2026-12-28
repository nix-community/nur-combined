# The packages locked in nimble.lock, each linked at its name, and a paths.nims
# with a path switch for each one's srcDir, which the configure phase adds to
# config.nims.
#
# nimble.lock has a checksum for every package, but of nimble's own format,
# which nix can't check. It also locks them to a git commit, which
# builtins.fetchGit can fetch in pure evaluation. Only that commit is fetched
# (`shallow`), not the whole repository.
{
  lib,
  runCommandLocal,
}:

{
  pname,
  lock,
}:
let
  lockJSON = lib.importJSON lock;

  # nimble locks the packages that tasks require (`taskRequires`, such as a test
  # framework) by task. The check phase needs them too. The build's own lock
  # wins when a task locks the same package
  packages = lib.foldl' (locked: task: task // locked) (lockJSON.packages or { }) (
    lib.attrValues (lockJSON.tasks or { })
  );

  # nim is a package to nimble too, but the build uses nixpkgs' compiler
  locked = removeAttrs packages [ "nim" ];

  fetchPackage =
    name: package:
    let
      # the URL's subdir query names the package's directory in its repository
      url = builtins.match "([^?]*)(\\?subdir=(.*))?" package.url;
      subdir = lib.elemAt url 2;
      repository = builtins.fetchGit {
        url = lib.elemAt url 0;
        rev = package.vcsRevision;
        shallow = true;
        submodules = true;
      };
      root = if subdir == null then repository else "${repository}/${subdir}";

      nimbleFiles = lib.filter (lib.hasSuffix ".nimble") (lib.attrNames (builtins.readDir root));

      # nimble's own default is the package's root
      srcDir = builtins.match "(.*\n)?[[:space:]]*srcDir[[:space:]]*=[[:space:]]*\"([^\"]*)\".*" (
        builtins.readFile "${root}/${lib.head nimbleFiles}"
      );
    in
    assert lib.assertMsg (package.downloadMethod == "git")
      "mkNimPackage: only git dependencies are supported, ${name} is downloaded with ${package.downloadMethod}";
    assert lib.assertMsg (nimbleFiles != [ ]) "mkNimPackage: ${name} has no .nimble file";
    {
      inherit root;
      srcDir = if srcDir == null then "" else lib.removePrefix "./" (lib.elemAt srcDir 1);
    };

  fetched = lib.mapAttrs fetchPackage locked;

  pathOf =
    name: package:
    lib.concatStringsSep "/" (
      [
        (placeholder "out")
        name
      ]
      ++ lib.optional (package.srcDir != "" && package.srcDir != ".") package.srcDir
    );
in
runCommandLocal "${pname}-nimble-deps"
  {
    paths = lib.concatStrings (
      lib.mapAttrsToList (name: package: ''
        switch("path", "${pathOf name package}")
      '') fetched
    );
    passAsFile = [ "paths" ];

    # the locked packages, by name
    passthru.packages = locked;
  }
  ''
    mkdir -p $out
    cp "$pathsPath" $out/paths.nims
    ${lib.concatStrings (
      lib.mapAttrsToList (
        name: package: "ln -s ${lib.escapeShellArg package.root} $out/${lib.escapeShellArg name}\n"
      ) fetched
    )}
  ''
