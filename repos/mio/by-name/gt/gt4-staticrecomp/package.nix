{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  fetchurl,
  p7zip,
  unzip,
  coreutils,
  runtimeShell,
  python3,
  nix,
  cacert,
  git,
  writeShellApplication,
  wineWow64Packages,
  winePackage ? wineWow64Packages.full,
  variant ? "latest",
}:

let
  variants = {
    stable = {
      pname = "gt4-staticrecomp-stable";
      stateName = "stable";
      # BEGIN update pins: stable
      version = "1.2.5";
      rev = "5d7a669bdecf5e60c0782ca449f48aacac3c7a32";
      src = fetchFromGitHub {
        owner = "moesuito";
        repo = "gt4-staticrecomp";
        inherit (variants.stable) rev;
        hash = "sha256-78YbTdMZMdMKFtF5t8VcrPZZ/dhWCCmORI2UQFUXNMQ=";
      };
      release = fetchurl {
        name = "GT4Recomp-Setup-1.2.5.exe";
        url = "https://github.com/moesuito/gt4-staticrecomp/releases/download/v1.2.5/GT4Recomp-Setup-1.2.5.exe";
        hash = "sha256-VW53JdERRvH3lhOBT7+WHhKZAAvVbffIgxoyQhMAOnQ=";
      };
      # END update pins: stable
      releaseSubdir = ".update-staging";
      game = "game/gt4vulkan.exe";
    };

    latest = {
      pname = "gt4-staticrecomp";
      stateName = "latest";
      # BEGIN update pins: latest
      version = "1.3.0-unstable-2026-11-11";
      rev = "b0008e8a93b05ff0556cb3347204699c225d85bc";
      src = fetchFromGitHub {
        owner = "moesuito";
        repo = "gt4-staticrecomp";
        inherit (variants.latest) rev;
        hash = "sha256-3v/K1m5fnFk4l5G5cf5bLLim6FPXPMBoTte5kwlfFgA=";
      };
      # Upstream does not publish a portable executable for main's tip. The
      # newest published beta payload is still the runnable Windows build; the
      # source revision above keeps the variant identity and update pin exact.
      release = fetchurl {
        name = "GT4Recomp-1.3.0-rc16-portable.zip";
        url = "https://github.com/moesuito/gt4-staticrecomp/releases/download/v1.3.0-rc16/GT4Recomp-1.3.0-rc16-portable.zip";
        hash = "sha256-ezLmbk5cmWLPurNAUgEG+v+aRBFRFaJB7xvNkK9RUWM=";
      };
      # END update pins: latest
      releaseSubdir = "";
      game = "game/gt4.exe";
    };
  };

  selected = variants.${variant};
  wine = lib.getExe winePackage;
  mkdir = lib.getExe' coreutils "mkdir";
in
assert lib.assertMsg (variants ? ${variant}) "gt4-staticrecomp: unknown variant '${variant}'";
stdenvNoCC.mkDerivation {
  inherit (selected) pname version src;

  strictDeps = true;
  dontUnpack = true;
  dontBuild = true;

  nativeBuildInputs = [
    p7zip
    unzip
  ];

  installPhase = ''
    runHook preInstall

    release="$TMPDIR/release"
    mkdir -p "$release"
    if [[ "${selected.release.name}" == *.zip ]]; then
      ${lib.getExe unzip} -q "${selected.release}" -d "$release"
    else
      ${lib.getExe' p7zip "7z"} x -y -o"$release" "${selected.release}" >/dev/null
    fi

    app="$out/share/${selected.pname}"
    mkdir -p "$app"
    if [ -n "${selected.releaseSubdir}" ]; then
      cp -a "$release/${selected.releaseSubdir}/." "$app/"
    else
      cp -a "$release/." "$app/"
    fi

    install -Dm644 ${selected.src}/LICENSE "$app/LICENSE-source.txt"
    install -Dm644 ${selected.src}/NOTICE.md "$app/NOTICE-source.md"

    mkdir -p "$out/bin"
    cat > "$out/bin/gt4recomp" <<'EOF'
    #!@shell@
    set -eu

    app='@app@'
    stamp='@out@'
    state_root="''${XDG_DATA_HOME:-''${HOME:?HOME or XDG_DATA_HOME must be set}/.local/share}/gt4-staticrecomp/@state@"
    program="$state_root/program"
    if [ ! -f "$program/.gt4-staticrecomp-staged" ] \
      || [ "$(cat "$program/.gt4-staticrecomp-staged")" != "$stamp" ]; then
      @mkdir@ -p "$program"
      cp -a "$app/." "$program/"
      chmod -R u+w "$program"
      printf '%s' "$stamp" > "$program/.gt4-staticrecomp-staged"
    fi

    executable=GT4Recomp.exe
    case "''${0##*/}" in
      gt4recomp-game) executable='@game@' ;;
    esac

    @mkdir@ -p "$state_root/wine"
    export WINEPREFIX="$state_root/wine"
    export WINEDEBUG="''${WINEDEBUG:--all}"
    exec '@wine@' "$program/$executable" "$@"
    EOF
    substituteInPlace "$out/bin/gt4recomp" \
      --replace-fail '@shell@' "${runtimeShell}" \
      --replace-fail '@app@' "$app" \
      --replace-fail '@out@' "$out" \
      --replace-fail '@state@' "${selected.stateName}" \
      --replace-fail '@game@' "${selected.game}" \
      --replace-fail '@mkdir@' "${mkdir}" \
      --replace-fail '@wine@' "${wine}"
    chmod 755 "$out/bin/gt4recomp"
    ln -s gt4recomp "$out/bin/gt4recomp-game"

    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck

    ${runtimeShell} -n "$out/bin/gt4recomp"
    test_home="$(mktemp -d)"
    HOME="$test_home" "$out/bin/gt4recomp-game" --portable-check \
      | grep -F '[portable] result: ok'

    runHook postInstallCheck
  '';

  passthru = {
    inherit variant;
    variants = lib.mapAttrs (_: value: value.src) variants;
    source = selected.src;
    release = selected.release;
    updateScript = writeShellApplication {
      name = "update-gt4-staticrecomp";
      runtimeInputs = [
        cacert
        git
        nix
        python3
      ];
      text = ''
        export SSL_CERT_FILE="${cacert}/etc/ssl/certs/ca-bundle.crt"
        root="$(${lib.getExe git} rev-parse --show-toplevel)"
        export GT4_STATICRECOMP_PACKAGE="$root/by-name/gt/gt4-staticrecomp/package.nix"
        exec ${python3}/bin/python3 ${./update.py} "$@"
      '';
    };
  };

  meta = {
    description =
      if variant == "stable" then
        "Gran Turismo 4 static recompilation (upstream Stable release)"
      else
        "Gran Turismo 4 static recompilation (upstream main snapshot)";
    homepage = "https://github.com/moesuito/gt4-staticrecomp";
    license = lib.licenses.mit;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    mainProgram = "gt4recomp";
    platforms = [ "x86_64-linux" ];
  };
}
