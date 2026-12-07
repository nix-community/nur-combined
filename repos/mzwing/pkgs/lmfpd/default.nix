# The npm package is upstream's release build: one bun bundle beside its reference bank, with only ink, react and terminal-link left external.
{
  lib,
  buildNpmPackage,
  makeWrapper,
  nodejs_24,
  source,
}: let
  pkgDir = "$out/lib/node_modules/lmfpd";
in
  buildNpmPackage {
    pname = "lmfpd";
    inherit (source) version npmDepsHash;

    # source.ts generates a private manifest depending on the published package, and its lock.
    src = lib.fileset.toSource {
      root = ./.;
      fileset = lib.fileset.unions [
        ./package.json
        ./package-lock.json
      ];
    };

    nodejs = nodejs_24;

    nativeBuildInputs = [makeWrapper];

    dontNpmBuild = true;
    preferLocalBuild = true;

    # Packing the private manifest would ship nothing, so nest the resolved tree under pkgDir
    installPhase = ''
      runHook preInstall

      mkdir -p $(dirname ${pkgDir})
      mv node_modules/lmfpd ${pkgDir}
      rm -rf node_modules/.bin node_modules/.package-lock.json
      mv node_modules ${pkgDir}/node_modules
      makeWrapper ${lib.getExe nodejs_24} $out/bin/fpd \
        --add-flags ${pkgDir}/bin/fpd.js

      runHook postInstall
    '';

    doInstallCheck = true;
    installCheckPhase = ''
      runHook preInstallCheck

      # Help renders through ink, so this also proves the three external packages resolve.
      # Drain stdout before grep -q closes the pipe, or ink's unmount flush hits EPIPE
      helpOutput="$($out/bin/fpd --help)"
      grep -qF -- '--baseurl' <<<"$helpOutput"

      runHook postInstallCheck
    '';

    meta = {
      description = "Model fingerprint detection: identify the LLM behind an API from a few hundred integers it writes";
      homepage = "https://github.com/Ikaleio/lm-detector";
      license = lib.licenses.mit;
      mainProgram = "fpd";
      maintainers = [
        {
          name = "mzwing";
        }
      ];
      platforms = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
    };
  }
