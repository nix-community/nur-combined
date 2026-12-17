{
  lib,
  stdenvNoCC,
}:

name: check:
if lib.isDerivation check then
  check
else
  let
    nativeCheckInputs = check.packages or [ ];

    checkScript =
      if check ? forEach || builtins.match ".*\\$file.*" (check.script or "") != null then
        ''
          for_each() {
            local file="$1"
            ${check.forEach or check.script}
          }

          for file in ./**; do
            if [[ -f "$file" ]]; then
              echo "checking $file"
              for_each "$(realpath "$file")"
            fi
          done
        ''
      else
        check.script or "";

    checkPhase = ''
      runHook preCheck

      export HOME=$(mktemp -d)
      export TREEFMT_TREE_ROOT=$(pwd)
      shopt -s globstar dotglob

      ${checkScript}

      shopt -u globstar dotglob
      runHook postCheck
    '';

    extraAttrs = removeAttrs check [
      "root"
      "files"
      "filter"
      "ignore"
      "include"
      "packages"
      "script"
      "forEach"
    ];

    sourceAttrs =
      if check ? root then
        {
          src = lib.fileset.toSource {
            inherit (check) root;
            fileset =
              let
                start = check.files or check.fileset or check.root;

                files = if builtins.isList start then lib.fileset.unions start else start;

                filtered =
                  if check ? filter then
                    lib.fileset.intersection files (lib.fileset.fileFilter check.filter check.root)
                  else
                    files;

                ignored =
                  if check ? ignore then
                    lib.fileset.difference filtered (
                      if builtins.isList check.ignore then lib.fileset.unions check.ignore else check.ignore
                    )
                  else
                    filtered;

                included =
                  if check ? include then
                    lib.fileset.union ignored (
                      if builtins.isList check.include then lib.fileset.unions check.include else check.include
                    )
                  else
                    ignored;
              in
              included;
          };
        }
      else if check ? src then
        { inherit (check) src; }
      else
        { dontUnpack = true; };
  in

  if check ? src && lib.isDerivation check.src then
    check.src.overrideAttrs (
      _: prev:
      let
        # the package's check and install check inputs are kept where the package has them, in the
        # same order as in stdenv, so the build sees the same inputs as the package. nixpkgs forces
        # doCheck off and drops the check inputs when the build platform can't run the package
        # (cross), so they're kept where the package asked for its check, and the check runs from
        # the build phase instead. The install check's are only kept where it runs (the derivation's
        # doInstallCheck is off when it can't).
        #
        # mkSwiftPackage's artifacts, which preBuild restores, are matched instead, as inputs with
        # headers change the C flags of the dependencies, which would be compiled again. They can
        # run their check without the package (swiftpmArtifactsArgs.doCheck). The inputs themselves
        # are the package's, as stdenv doesn't keep them on the derivation, so swiftpmArtifactsArgs
        # shouldn't change them
        artifacts = check.src.swiftpmArtifacts or null;
        withCheckInputs = if artifacts != null then artifacts.doCheck or false else prev.doCheck or false;
        withInstallCheckInputs =
          (if artifacts != null then artifacts else check.src).doInstallCheck or false;
      in
      # extraAttrs still holds the package itself as src
      removeAttrs extraAttrs [ "src" ]
      // {
        inherit name;
        buildInputs =
          (prev.buildInputs or [ ])
          ++ lib.optionals withCheckInputs (prev.checkInputs or [ ])
          ++ lib.optionals withInstallCheckInputs (prev.installCheckInputs or [ ]);
        nativeBuildInputs =
          (prev.nativeBuildInputs or [ ])
          ++ lib.optionals withCheckInputs (prev.nativeCheckInputs or [ ])
          ++ lib.optionals withInstallCheckInputs (prev.nativeInstallCheckInputs or [ ])
          ++ nativeCheckInputs;
        env = (prev.env or { }) // (extraAttrs.env or { });
        # keep the build hooks (mkRustPackage restores target/ in preBuild), skip the build itself
        dontBuild = false;
        buildPhase = ''
          runHook preBuild
          runHook postBuild

          ${checkPhase}
        '';
        doCheck = false;
        dontInstall = false;
        installPhase = ''
          for output in $(getAllOutputNames); do
            touch "''${!output}"
          done
        '';
        doInstallCheck = false;
        dontFixup = true;
      }
    )
  else
    stdenvNoCC.mkDerivation (
      extraAttrs
      // {
        inherit name checkPhase nativeCheckInputs;

        dontBuild = true;
        doCheck = true;
        installPhase = "touch $out";
        dontFixup = true;
      }
      // sourceAttrs
    )
