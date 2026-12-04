{
  lib,
  stdenv,
  fetchFromGitHub,
  python3,
  python3Packages,
  nix-update,
  writeShellApplication,
}:

let
  pythonEnv = python3.withPackages (packages: [
    packages.capstone
    packages.lz4
  ]);
in
stdenv.mkDerivation (finalAttrs: {
  pname = "sp2recomp";
  version = "1.0.4";

  src = fetchFromGitHub {
    owner = "bangmcpe3321";
    repo = "sp2recomp";
    tag = "v${finalAttrs.version}";
    hash = "sha256-cFbSlqVfK2ikCbK3pU0zBZPQap/346pNZSrXv7KisZY=";
  };

  buildInputs = [
    pythonEnv
  ];

  dontBuild = true;

  installPhase = ''
        runHook preInstall
        mkdir -p "$out/share/sp2recomp" "$out/bin"
        cp -R . "$out/share/sp2recomp/"

        for action in generate build; do
          case "$action" in
            generate) script=generate.py ;;
            build) script=build.py ;;
          esac
          cat > "$out/bin/sp2recomp-$action" <<'EOF'
    #!@BASH@
    set -euo pipefail
    state="''${SP2_RECOMP_WORKDIR:-''${XDG_DATA_HOME:-$HOME/.local/share}/sp2recomp/${finalAttrs.version}}"
    if [ ! -f "''${state}/.source-ready" ]; then
      mkdir -p "''${state}"
      cp -R "@SOURCE@/." "''${state}/"
      chmod -R u+w "''${state}"
      touch "''${state}/.source-ready"
    fi
    cd "''${state}/v552"
    exec @PYTHON@ "''${state}/v552/@SCRIPT@" "''${@}"
    EOF
          substituteInPlace "$out/bin/sp2recomp-$action" \
            --replace-fail '@BASH@' '${stdenv.shell}' \
            --replace-fail '@SOURCE@' "$out/share/sp2recomp" \
            --replace-fail '@PYTHON@' '${pythonEnv}/bin/python' \
            --replace-fail '@SCRIPT@' "$script"
          chmod +x "$out/bin/sp2recomp-$action"
        done
        runHook postInstall
  '';

  passthru.updateScript = writeShellApplication {
    name = "update-sp2recomp";
    runtimeInputs = [ nix-update ];
    text = ''
      nix-update sp2recomp
    '';
  };

  meta = {
    description = "Splatoon 2 v5.5.2 source recompiler and Windows runtime build tools";
    longDescription = ''
      Packages the source and build tools for the Windows x64 Splatoon 2
      recompiler. Building the game executable requires the user's own USA
      v5.5.2 ExeFS and the LLVM-MinGW toolchain; the generated executable is
      Windows-only. Supply SP2_V552_EXEFS and SP2_V552_DATA before generation.
      Build output is written to SP2_RECOMP_WORKDIR, or to the versioned
      sp2recomp directory under XDG_DATA_HOME by default.
    '';
    homepage = "https://github.com/bangmcpe3321/sp2recomp";
    license = lib.licenses.mit;
    mainProgram = "sp2recomp-build";
    platforms = lib.platforms.linux;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
  };
})
