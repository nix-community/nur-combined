{
  lib,
  buildNpmPackage,
  fetchFromGitLab,
  nix-update-script,
}:
buildNpmPackage (finalAttrs: {
  pname = "bgd-browser";
  version = "0-unstable-2026-12-09";
  __structuredAttrs = true;

  src = fetchFromGitLab {
    owner = "BuildGrid";
    repo = "bgd-browser";
    rev = "8f824e20847f9724f9f8d0e6468af4bb39e546f4";
    hash = "sha256-qgi/8jUeiKDEudf0lsP1NO2zH7so23K2OYi1WXDx7/4=";
  };

  npmDepsHash = "sha256-aeLnbcfqwSQIS4aOYvotoIl5pH65Ql9q/Fc2vsqPu6w=";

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
