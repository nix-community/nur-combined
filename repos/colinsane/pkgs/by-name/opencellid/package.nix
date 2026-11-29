{
  _experimental-update-script-combinators,
  curl,
  fetchFromGitea,
  git,
  gzip,
  lib,
  nix-update-script,
  stdenvNoCC,
  update-guard,
  writeShellApplication,
}:

stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "opencellid";
  version = "0-unstable-2026-11-29";

  src = fetchFromGitea {
    domain = "git.uninsane.org";
    owner = "colin";
    repo = "opencellid-mirror";
    rev = "48065ef8e836e56ae64b9c61c650ae56198b7b5d";
    hash = "sha256-QUpgsreEbusug7saPLQ5fCunPYo22znpTYckR22+1Uo=";
  };

  dontBuild = true;

  installPhase = ''
    runHook preInstall

    mkdir -p $out/share/opencellid
    cp cell_towers.csv $out/share/opencellid

    runHook postInstall
  '';

  passthru = {
    updateFromMirror = nix-update-script {
      extraArgs = [
        "--version"
        "branch"
      ];
    };
    opencellid-update-script = writeShellApplication {
      name = "opencellid-update-script";
      runtimeInputs = [
        curl
        git
        gzip
      ];
      text = ''
        set -x
        pushd "$(mktemp -d opencellid.XXXXXXXX --tmpdir)"

        git clone git@git.uninsane.org:colin/opencellid-mirror.git
        cd opencellid-mirror
        ./update

        # with `git gc` a daily commit is compressed from ~160MB -> 4-8MB (as measured by the reported size of .git dir).
        # not sure if this affects the size when pushed to the remote though.
        git gc
        git push origin master

        popd
      '';
    };
    updateFromOpenCellId = lib.getExe finalAttrs.passthru.opencellid-update-script;
    updateScript = _experimental-update-script-combinators.sequence [
      update-guard.weekly
      finalAttrs.passthru.updateFromOpenCellId
      finalAttrs.passthru.updateFromMirror
    ];
  };

  meta = {
    description = "100M-ish csv database of known celltower positions";
    homepage = "https://opencellid.org";
    maintainers = with lib.maintainers; [ colinsane ];
  };
})
