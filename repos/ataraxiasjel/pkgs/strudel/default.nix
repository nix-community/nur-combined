{
  lib,
  stdenvNoCC,
  fetchFromGitea,
  fetchPnpmDeps,
  pnpmConfigHook,
  pnpm_11,
  nodejs_24,
  nix-update-script,
  makeWrapper,
  miniserve,
  writeShellScript,
  xdg-utils,
  withServer ? false,
}:

let
  pnpm = pnpm_11;
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "strudel";
  version = "0-unstable-2026-12-11";

  __structuredAttrs = true;
  strictDeps = true;

  src = fetchFromGitea {
    domain = "codeberg.org";
    owner = "uzu";
    repo = "strudel";
    rev = "9c04477d126e75022a22219a46945959e8e93f89";
    hash = "sha256-OYHvBFqa3cQvJ+8KEHkXTTYuWIZ47+dzzuRDJmPJapQ=";
  };

  pnpmDeps = fetchPnpmDeps {
    inherit (finalAttrs) pname version src;
    inherit pnpm;
    fetcherVersion = 4;
    # fetchPnpmDeps does not disable pnpm's time-based lockfile policy, so a
    # pinned lockfile can fail the minimumReleaseAge check as time passes.
    prePnpmInstall = ''
      export pnpm_config_trust_lockfile=true
    '';
    hash = "sha256-hr/4Ikfnm2Z2Do3YwUOCMsHOwV0AkWrY8ofXeCAutBk=";
  };

  nativeBuildInputs = [
    nodejs_24
    pnpmConfigHook
    pnpm
  ]
  ++ lib.optionals withServer [ makeWrapper ];

  env.ASTRO_TELEMETRY_DISABLED = "1";

  buildPhase = ''
    runHook preBuild

    # Generates ./doc.json, imported by website/src/docs/*.jsx and the REPL
    # Reference panel; equivalent of the root package.json `prebuild` script.
    pnpm run jsdoc-json

    pnpm --dir website build

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p $out/share
    cp -a website/dist $out/share/strudel
    ${lib.optionalString withServer ''
      install -Dm755 ${./strudel.sh} $out/bin/strudel
    ''}

    runHook postInstall
  '';

  postFixup = lib.optionalString withServer ''
    wrapProgram $out/bin/strudel \
      --set-default STRUDEL_ROOT $out/share/strudel \
      --prefix PATH : ${
        lib.makeBinPath [
          miniserve
          xdg-utils
        ]
      }
  '';

  passthru.updateScript = [
    (writeShellScript "strudel-update-script" ''
      set -uo pipefail

      status=0
      ${
        lib.escapeShellArgs (nix-update-script {
          extraArgs = [ "--version=branch" ];
        })
      } || status=$?

      # nix-update writes the tag-derived version before refreshing hashes;
      # normalize it even if a later step fails, then preserve the status.
      ${
        lib.escapeShellArgs [
          ./fixup-version.sh
          "./pkgs/strudel"
        ]
      } || status=$?

      exit "$status"
    '')
  ];

  meta = {
    description = "Music live coding environment for the browser (strudel.cc)";
    homepage = "https://strudel.cc";
    downloadPage = "https://codeberg.org/uzu/strudel";
    license = lib.licenses.agpl3Plus;
    inherit (nodejs_24.meta) platforms;
    maintainers = with lib.maintainers; [ ataraxiasjel ];
  }
  // lib.optionalAttrs withServer { mainProgram = "strudel"; };
})
