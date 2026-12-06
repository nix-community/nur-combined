# Builds a copy of a cargo workspace that contains only its manifests, lockfile,
# cargo config and empty stubs for every target. Everything is read at eval
# time and written with `builtins.toFile`, so the result only changes when those
# files change, not when any other source file does.
#
# The versions of local crates are set to 0.0.0 in both the manifests and the
# lockfile, so bumping the version doesn't change the result either. The
# normalized lockfile is available as `lockFileContents`.
#
# Lint configuration is removed from the manifests and the stubs allow every
# lint, so check commands like `cargo clippy -- -D warnings` pass on them.
#
# Crates that a `[patch]` or `[replace]` entry points at by path are kept whole,
# with their versions and lints, along with the local crates they depend on:
# registry crates that depend on them are compiled against their real sources.
# They are listed in `keptCrates`, all local crates in `crates`, and the
# workspace root in `workspace`.
{
  lib,
  runCommandLocal,
}:

{
  src,
  # name of the directory the source is unpacked to
  name,
  # path of the workspace root relative to `src`
  cargoDir ? "",
  # contents of the workspace's Cargo.lock, read from `src` by default
  lockFileContents ? null,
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
        filter = null;
      }
    else if lib.isAttrs src && src ? _isLibCleanSourceWith && lib.isPath src.origSrc then
      {
        root = src.origSrc;
        inherit (src) filter;
      }
    else
      {
        root = "${src}";
        filter = null;
      };

  srcPath = rel: if rel == "" then source.root else source.root + "/${rel}";

  # whether the filter keeps `rel` and every directory containing it, like
  # copying the source does
  included =
    rel:
    let
      segments = lib.splitString "/" rel;
      keeps =
        n:
        let
          path = srcPath (lib.concatStringsSep "/" (lib.take n segments));
        in
        source.filter (toString path) (builtins.readFileType path);
    in
    source.filter == null || rel == "" || lib.all keeps (lib.range 1 (lib.length segments));

  joinPath =
    a: b:
    if a == "" then
      b
    else if b == "" then
      a
    else
      "${a}/${b}";

  # resolves `.` and `..` segments, returning null if the path leaves `src`
  normalize =
    path:
    let
      segments = lib.filter (s: s != "" && s != ".") (lib.splitString "/" path);
      resolved = lib.foldl' (
        acc: segment:
        if acc == null then
          null
        else if segment == ".." then
          if acc == [ ] then null else lib.init acc
        else
          acc ++ [ segment ]
      ) [ ] segments;
    in
    if resolved == null then null else lib.concatStringsSep "/" resolved;

  exists = rel: builtins.pathExists (srcPath rel) && included rel;
  isDir = rel: exists rel && builtins.readFileType (srcPath rel) == "directory";
  listDir =
    rel:
    let
      keep =
        entry: type: source.filter == null || source.filter (toString (srcPath (joinPath rel entry))) type;
    in
    if isDir rel then lib.filterAttrs keep (builtins.readDir (srcPath rel)) else { };
  readFile = rel: builtins.unsafeDiscardStringContext (builtins.readFile (srcPath rel));

  isCrate = rel: rel != null && exists (joinPath rel "Cargo.toml");
  manifest = rel: fromTOML (readFile (joinPath rel "Cargo.toml"));

  lockFile =
    let
      rel = joinPath (normalize cargoDir) "Cargo.lock";
    in
    if lockFileContents != null then
      lockFileContents
    else
      assert lib.assertMsg (exists rel)
        "mkRustPackage: no Cargo.lock found at '${rel}' in ${toString (srcPath "")}";
      readFile rel;

  # expands `*` and `?` in workspace member globs
  expandGlob =
    pattern:
    let
      toRegex = lib.replaceStrings [ "\\*" "\\?" ] [ "[^/]*" "[^/]" ];
      expandSegment =
        bases: segment:
        if lib.hasInfix "*" segment || lib.hasInfix "?" segment then
          lib.concatMap (
            base:
            lib.mapAttrsToList (entry: _: joinPath base entry) (
              lib.filterAttrs (
                entry: type: type == "directory" && builtins.match (toRegex (lib.escapeRegex segment)) entry != null
              ) (listDir base)
            )
          ) bases
        else
          map (base: joinPath base segment) bases;
    in
    lib.foldl' expandSegment [ "" ] (lib.splitString "/" pattern);

  depKeys = [
    "dependencies"
    "dev-dependencies"
    "dev_dependencies"
    "build-dependencies"
    "build_dependencies"
  ];

  # crates that replace registry crates, their versions have to stay intact
  patchedCrates =
    rel: toml:
    map (dep: normalize (joinPath rel dep.path)) (
      lib.filter (dep: lib.isAttrs dep && dep ? path) (
        lib.concatMap lib.attrValues (lib.attrValues (toml.patch or { }))
        ++ lib.attrValues (toml.replace or { })
      )
    );

  # crates referenced by a manifest: workspace members and path dependencies
  referencedCrates =
    rel: toml:
    let
      depTables = table: lib.concatMap (key: lib.attrValues (table.${key} or { })) depKeys;

      deps =
        depTables toml
        ++ lib.concatMap depTables (lib.attrValues (toml.target or { }))
        ++ lib.attrValues (toml.workspace.dependencies or { })
        ++ lib.concatMap lib.attrValues (lib.attrValues (toml.patch or { }))
        ++ lib.attrValues (toml.replace or { });

      pathDeps = map (dep: normalize (joinPath rel dep.path)) (
        lib.filter (dep: lib.isAttrs dep && dep ? path) deps
      );

      excluded = map (path: normalize (joinPath rel path)) (toml.workspace.exclude or [ ]);
      members = lib.subtractLists excluded (
        lib.concatMap (
          glob:
          let
            pattern = normalize (joinPath rel glob);
          in
          lib.optionals (pattern != null) (expandGlob pattern)
        ) (toml.workspace.members or [ ])
      );
    in
    lib.filter isCrate (members ++ pathDeps);

  crates = map (item: item.key) (
    builtins.genericClosure {
      startSet = [ { key = normalize cargoDir; } ];
      operator = item: map (key: { inherit key; }) (referencedCrates item.key (manifest item.key));
    }
  );

  # patched crates and the local crates they depend on, which are kept whole
  kept = map (item: item.key) (
    builtins.genericClosure {
      startSet = map (key: { inherit key; }) (
        lib.filter isCrate (lib.concatMap (rel: patchedCrates rel (manifest rel)) crates)
      );
      operator = item: map (key: { inherit key; }) (referencedCrates item.key (manifest item.key));
    }
  );
  isKept = rel: lib.elem rel kept;

  # kept crates that inherit the workspace's lints, which have to stay then
  inheritsLints = lib.any (rel: (manifest rel).lints.workspace or false) kept;

  # names and versions of the crates whose version is set to 0.0.0
  normalizedPackages =
    let
      names = lib.concatMap (
        rel: lib.optional (!isKept rel && manifest rel ? package.name) (manifest rel).package.name
      ) crates;
    in
    lib.filter (pkg: !(pkg ? source) && lib.elem pkg.name names) ((fromTOML lockFile).package or [ ]);

  # edits the lockfile as text to keep its formatting, so cargo doesn't rewrite it
  normalizedLock =
    let
      separator = "\n[[package]]\n";
      normalizeBlock =
        block:
        if lib.hasInfix "\nsource = " block then
          block
        else
          builtins.replaceStrings
            (map (pkg: "name = \"${pkg.name}\"\nversion = \"${pkg.version}\"\n") normalizedPackages)
            (map (pkg: "name = \"${pkg.name}\"\nversion = \"0.0.0\"\n") normalizedPackages)
            block;
    in
    builtins.replaceStrings (map (pkg: "\"${pkg.name} ${pkg.version}\"") normalizedPackages)
      (map (pkg: "\"${pkg.name} 0.0.0\"") normalizedPackages)
      (lib.concatStringsSep separator (map normalizeBlock (lib.splitString separator lockFile)));

  normalizeManifest =
    rel: toml:
    let
      # path dependencies don't need a version, and it might not match anymore
      normalizeDeps =
        table:
        table
        // lib.genAttrs (lib.filter (key: table ? ${key}) depKeys) (
          key:
          lib.mapAttrs (
            _: dep: if lib.isAttrs dep && dep ? path then removeAttrs dep [ "version" ] else dep
          ) table.${key}
        );

      normalizeVersion =
        table: table // lib.optionalAttrs (lib.isString (table.version or null)) { version = "0.0.0"; };
    in
    # lints only apply to local crates, so removing them doesn't affect the
    # dependencies. Kept crates keep them, as cargo rebuilds a crate when they change
    removeAttrs (normalizeDeps toml) (lib.optional (!isKept rel) "lints")
    // lib.optionalAttrs (toml ? target) { target = lib.mapAttrs (_: normalizeDeps) toml.target; }
    // lib.optionalAttrs (toml ? package && !isKept rel) {
      package = normalizeVersion toml.package;
    }
    // lib.optionalAttrs (toml ? workspace) {
      workspace =
        removeAttrs toml.workspace (lib.optional (!inheritsLints) "lints")
        // lib.optionalAttrs (toml.workspace ? package) {
          package = normalizeVersion toml.workspace.package;
        }
        // lib.optionalAttrs (toml.workspace ? dependencies) {
          inherit (normalizeDeps { inherit (toml.workspace) dependencies; }) dependencies;
        };
    };

  # serializes everything as inline tables, which is valid if not pretty
  toTOML =
    let
      toValue =
        value:
        if lib.isAttrs value then
          "{ ${lib.concatStringsSep ", " (lib.mapAttrsToList toKeyValue value)} }"
        else if lib.isList value then
          "[${lib.concatMapStringsSep ", " toValue value}]"
        else
          builtins.toJSON value;
      toKeyValue = key: value: "${builtins.toJSON key} = ${toValue value}";
    in
    value: lib.concatMapStrings (line: "${line}\n") (lib.mapAttrsToList toKeyValue value);

  # target source files cargo would discover or was told about
  crateFiles =
    rel:
    let
      toml = manifest rel;

      existing = lib.filter (path: exists (joinPath rel path));

      discover =
        dir:
        lib.concatLists (
          lib.mapAttrsToList (
            entry: type:
            if type != "directory" && lib.hasSuffix ".rs" entry then
              [ "${dir}/${entry}" ]
            else if type == "directory" then
              existing [ "${dir}/${entry}/main.rs" ]
            else
              [ ]
          ) (listDir (joinPath rel dir))
        );

      explicit =
        lib.concatMap
          (kind: lib.concatMap (target: lib.optional (target ? path) target.path) (toml.${kind} or [ ]))
          [
            "bin"
            "example"
            "test"
            "bench"
          ];

      build = toml.package.build or true;

      libs = lib.optional (toml.lib.path or null != null) toml.lib.path ++ existing [ "src/lib.rs" ];

      mains =
        explicit
        ++ existing [ "src/main.rs" ]
        ++ lib.concatMap discover [
          "src/bin"
          "examples"
          "tests"
          "benches"
        ]
        ++ (
          if lib.isString build then
            [ build ]
          else if build then
            existing [ "build.rs" ]
          else
            [ ]
        );

      stubs = content: paths: lib.genAttrs (map (path: joinPath rel (normalize path)) paths) (_: content);

      # lints can still be enabled on the command line, and `fn main() {}` trips
      # clippy::missing_const_for_fn
      allowLints = "#![allow(warnings, clippy::all, clippy::cargo, clippy::nursery, clippy::pedantic, clippy::restriction)]\n";
    in
    {
      ${joinPath rel "Cargo.toml"} = toTOML (normalizeManifest rel toml);
    }
    // lib.optionalAttrs (!isKept rel) (
      stubs "${allowLints}fn main() {}\n" mains // stubs allowLints libs
    );

  # store path of just a kept crate's directory, without the crates nested in
  # it, which are added separately
  crateSource =
    rel:
    let
      nested = map (crate: toString (srcPath crate)) (
        lib.filter (crate: crate != rel && lib.hasPrefix (if rel == "" then "" else "${rel}/") crate) crates
      );
    in
    builtins.path {
      name = lib.strings.sanitizeDerivationName (baseNameOf "${name}/${rel}");
      path = srcPath rel;
      filter =
        path: type: (source.filter == null || source.filter path type) && !lib.elem (toString path) nested;
    };

  # cargo config and lockfile, which affect how dependencies are built
  extraFiles =
    lib.genAttrs (lib.filter exists (
      lib.unique (
        lib.concatMap
          (dir: [
            (joinPath dir ".cargo/config.toml")
            (joinPath dir ".cargo/config")
          ])
          [
            ""
            cargoDir
          ]
      )
    )) readFile
    // {
      ${joinPath cargoDir "Cargo.lock"} = normalizedLock;
    };

  files = lib.foldl' (acc: rel: acc // crateFiles rel) extraFiles crates;
in

assert lib.assertMsg (isCrate (normalize cargoDir))
  "mkRustPackage: no Cargo.toml found at '${cargoDir}' in ${toString (srcPath "")}, the source must be a directory";

runCommandLocal name
  {
    passthru = {
      lockFileContents = normalizedLock;
      workspace = normalize cargoDir;
      inherit crates;
      keptCrates = kept;
    };
  }
  ''
    mkdir -p "$out"
    ${
      # kept crates are copied first, their manifests are replaced by the normalized ones
      lib.concatMapStrings (rel: ''
        mkdir -p "$out/${rel}"
        cp -rT ${crateSource rel} "$out/${rel}"
        chmod -R u+w "$out/${rel}"
      '') kept
    }${
      lib.concatStrings (
        lib.mapAttrsToList (path: content: ''
          install -Dm644 ${builtins.toFile "dummy" content} "$out/${path}"
        '') files
      )
    }
  ''
