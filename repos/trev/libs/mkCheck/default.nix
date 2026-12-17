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
    let
      installCheck = check.src.doInstallCheck or false;
    in
    check.src.overrideAttrs (
      _: prev:
      # extraAttrs still holds the package itself as src
      removeAttrs extraAttrs [ "src" ]
      // {
        inherit name;
        # nixpkgs forces doCheck off and drops check inputs when the build platform can't run the package (cross),
        # so promote the check inputs to build inputs and run the check from the build phase instead.
        # The install check's inputs are kept too, where the package has them (the derivation's
        # doInstallCheck is off when it can't run), after the check inputs as in stdenv, so the build
        # sees the same inputs as the package (mkSwiftPackage's artifacts are built with them)
        buildInputs =
          (prev.buildInputs or [ ])
          ++ (prev.checkInputs or [ ])
          ++ lib.optionals installCheck (prev.installCheckInputs or [ ]);
        nativeBuildInputs =
          (prev.nativeBuildInputs or [ ])
          ++ (prev.nativeCheckInputs or [ ])
          ++ lib.optionals installCheck (prev.nativeInstallCheckInputs or [ ])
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
