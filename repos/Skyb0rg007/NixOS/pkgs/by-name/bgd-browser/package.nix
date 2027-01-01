{
  lib,
  buildNpmPackage,
  fetchFromGitLab,
  nix-update-script,
}:
buildNpmPackage (finalAttrs: {
  pname = "bgd-browser";
  version = "0-unstable-2026-12-16";
  __structuredAttrs = true;

  src = fetchFromGitLab {
    owner = "BuildGrid";
    repo = "bgd-browser";
    rev = "e9a50be21daec8b26cc0185951b3736dac9af787";
    hash = "sha256-WEhIys8DoGL3G+105Ea2w4UN2KvwLuETnP5RrN/yT1Q=";
  };

  npmDepsHash = "sha256-aeLnbcfqwSQIS4aOYvotoIl5pH65Ql9q/Fc2vsqPu6w=";

  doCheck = true;
  checkPhase = ''
    runHook preCheck

    npx vitest run

    runHook postCheck
  '';

  # `npm pack` honours .gitignore, which excludes the built frontend
  postInstall = ''
    cp -r dist $out/lib/node_modules/bgd-browser/
  '';

  passthru.updateScript = nix-update-script {
    extraArgs = [ "--version=branch" ];
  };

  meta = {
    description = "Web-based UI for browsing a BuildGrid deployment";
    longDescription = ''
      A web-based UI for browsing Operations, Actions and CAS content in a
      BuildGrid deployment.
    '';
    homepage = "https://buildgrid.build";
    mainProgram = "bgd-browser";
    platforms = lib.platforms.linux;
    license = lib.licenses.asl20;
    maintainers = [ lib.maintainers.skyesoss ];
  };
})
