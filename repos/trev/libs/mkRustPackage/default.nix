# Wraps rustPlatform.buildRustPackage, building the dependencies in a separate
# derivation (`cargoArtifacts`) from a stubbed copy of the workspace, so that
# source changes only rebuild the workspace crates.
#
# Dependencies are vendored with importCargoLock from Cargo.lock (read from
# `src`, or `cargoLock.lockFile`/`cargoLock.lockFileContents`), so `cargoHash`
# isn't needed and is ignored. Both derivations use the vendor directory from
# the store, as cargo fingerprints registry crates by their path. Its path is
# remapped in the compiled crates, so that panic locations don't keep it alive.
{
  lib,
  runCommandLocal,
  rustPlatform,
  zstd,
}:

let
  mkDummySrc = import ./dummySrc.nix { inherit lib runCommandLocal; };

  # attributes that are specific to the real source or output. The check phase is
  # kept, so the dependencies of custom check commands (e.g. cargo clippy) are
  # built too. It runs against the stubs, so it can't rely on other source files,
  # override it with `cargoArtifactsArgs.checkPhase` if it does.
  depsExcludedArgs = [
    "src"
    "srcs"
    "cargoArtifacts"
    "cargoArtifactsArgs"
    "cargoHash"
    "cargoLock"
    "cargoDeps"
    "cargoDepsName"
    "cargoDepsHook"
    "cargoPatches"
    "depsExtraArgs"
    "patches"
    "preUnpack"
    "unpackPhase"
    "postUnpack"
    "prePatch"
    "patchPhase"
    "postPatch"
    "preConfigure"
    "postConfigure"
    "preBuild"
    "buildPhase"
    "postBuild"
    "preInstall"
    "installPhase"
    "postInstall"
    "doInstallCheck"
    "preInstallCheck"
    "installCheckPhase"
    "postInstallCheck"
    "nativeInstallCheckInputs"
    "installCheckInputs"
    "outputs"
    "separateDebugInfo"
    "preFixup"
    "fixupPhase"
    "postFixup"
    "passthru"
    "meta"
    "name"
    "pname"
    "version"
  ];

  # relative to the source root, a symlink to the vendor directory
  cargoVendorDir = ".nix-cargo-vendor";

  # importCargoLock's config points to a relative directory, replace it with the
  # vendor directory's real path, which cargoSetupHook substitutes for @vendor@
  mkVendor =
    cargoLock:
    let
      vendor = rustPlatform.importCargoLock cargoLock;
    in
    runCommandLocal "cargo-vendor-dir" { } ''
      mkdir -p $out/.cargo
      ln -s ${vendor}/* $out/
      substitute ${vendor}/.cargo/config.toml $out/.cargo/config.toml \
        --replace-fail 'directory = "cargo-vendor-dir"' 'directory = "@vendor@"'
    '';

  linkVendor = vendor: ''
    ln -s ${vendor} "$sourceRoot/''${cargoRoot:+$cargoRoot/}${cargoVendorDir}"
  '';

  stripHash =
    name:
    if builtins.match "[0-9a-z]{32}-.*" name != null then builtins.substring 33 (-1) name else name;
in

lib.extendMkDerivation {
  constructDrv = rustPlatform.buildRustPackage;

  excludeDrvArgNames = [
    "cargoArtifactsArgs"
    "cargoHash"
    "cargoLock"
  ];

  extendDrvArgs =
    _finalAttrs:
    {
      src,
      sourceRoot ? null,
      cargoRoot ? null,
      nativeBuildInputs ? [ ],
      cargoLock ? { },
      # extra arguments for the dependency derivation
      cargoArtifactsArgs ? { },
      ...
    }@args:

    assert lib.assertMsg (
      !(args ? cargoVendorDir || args ? cargoDeps)
    ) "mkRustPackage: cargoVendorDir and cargoDeps are not supported, use cargoLock instead";

    let
      srcName = stripHash (baseNameOf (builtins.unsafeDiscardStringContext "${src}"));

      # paths of the source root and the workspace relative to `src`
      sourceDir = lib.concatStringsSep "/" (lib.drop 1 (lib.splitString "/" (toString sourceRoot)));
      cargoDir = lib.concatStringsSep "/" (
        lib.filter (s: s != "") [
          sourceDir
          (toString cargoRoot)
        ]
      );

      dummySrc = mkDummySrc {
        inherit src cargoDir;
        name = srcName;
        lockFileContents =
          cargoLock.lockFileContents or (
            if cargoLock ? lockFile then
              builtins.unsafeDiscardStringContext (builtins.readFile cargoLock.lockFile)
            else
              null
          );
      };

      # vendored from the normalized lockfile, so it doesn't change with the version
      vendor = mkVendor (
        {
          allowBuiltinFetchGit = !(cargoLock ? outputHashes);
        }
        // removeAttrs cargoLock [
          "lockFile"
          "lockFileContents"
        ]
        // {
          inherit (dummySrc) lockFileContents;
        }
      );

      # must be identical in both derivations, cargo fingerprints the flags
      RUSTFLAGS = [ "--remap-path-prefix=${vendor}=/cargo-vendor" ] ++ lib.toList (args.RUSTFLAGS or [ ]);

      # crate directories relative to the source root, where the build starts
      fromSourceDir =
        rels:
        lib.filter (rel: rel != null && rel != "") (
          map (
            rel:
            if sourceDir == "" then
              rel
            else if lib.hasPrefix "${sourceDir}/" rel then
              lib.removePrefix "${sourceDir}/" rel
            else
              null
          ) rels
        );
      keptCrates = fromSourceDir dummySrc.keptCrates;
      stubbedCrates = fromSourceDir (lib.subtractLists dummySrc.keptCrates dummySrc.crates);
      workspaceDir = lib.findFirst (_: true) "" (fromSourceDir [ dummySrc.workspace ]);

      # crates are built from stubs in the dependency derivation, their real
      # sources are made newer so cargo rebuilds them. Kept crates were built from
      # their real sources and stay fresh, along with the registry crates built
      # against them. Each crate's files are touched without the crates nested in
      # it, and without the workspace's Cargo.toml, which clippy records as an
      # input of every member it lints, kept crates included. Stubbed crates are
      # still rebuilt, as their sources are touched. Cargo records that file by
      # its absolute path, so on Darwin, where each build runs in a different
      # directory, clippy checks kept crates again anyway
      touchSources =
        let
          prefix = dir: if dir == "" then "" else "${dir}/";
          touchDir =
            dir:
            let
              nested = lib.filter (crate: lib.hasPrefix (prefix dir) crate) (keptCrates ++ stubbedCrates);
              excluded = nested ++ lib.optional (dir == workspaceDir) "${prefix dir}Cargo.toml";
            in
            "find ${lib.escapeShellArg "./${dir}"} \\( -path ./target"
            + lib.concatMapStrings (path: " -o -path ${lib.escapeShellArg "./${path}"}") excluded
            + " \\) -prune -o -type f -exec touch {} +";
        in
        if keptCrates == [ ] || args ? cargoArtifacts then
          "find . -path ./target -prune -o -type f -exec touch {} +"
        else
          lib.concatMapStringsSep "\n" touchDir ([ "" ] ++ stubbedCrates);

      cargoArtifacts = rustPlatform.buildRustPackage (
        removeAttrs args depsExcludedArgs
        // {
          # without the version, which would change the output path
          name = "${args.pname or (lib.getName args.name)}-deps";

          src = dummySrc;

          inherit cargoVendorDir RUSTFLAGS;
          cargoDepsHook = linkVendor vendor;

          nativeBuildInputs = nativeBuildInputs ++ [ zstd ];

          installPhase = ''
            runHook preInstall

            mkdir -p $out
            tar --create --owner=0 --group=0 --numeric-owner target \
              | zstd -T$NIX_BUILD_CORES -o $out/target.tar.zst

            runHook postInstall
          '';

          dontFixup = true;
        }
        // cargoArtifactsArgs
      );
    in
    {
      cargoArtifacts = args.cargoArtifacts or cargoArtifacts;

      inherit cargoVendorDir RUSTFLAGS;
      cargoDepsHook = linkVendor vendor + args.cargoDepsHook or "";

      disallowedReferences = args.disallowedReferences or [ ] ++ [ vendor ];

      nativeBuildInputs = nativeBuildInputs ++ [ zstd ];

      preBuild = ''
        if [ -n "''${cargoArtifacts-}" ]; then
          echo "Restoring cargo artifacts from $cargoArtifacts"
          zstd -d "$cargoArtifacts/target.tar.zst" --stdout | tar --extract
          ${touchSources}
        fi
      ''
      + args.preBuild or "";
    };
}
