{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
}:

buildNpmPackage (finalAttrs: {
  pname = "pi-claude-code-ui";
  version = "1.0.118";

  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "FammasMaz";
    repo = "pi-claude-code-ui";
    rev = "0917a7035ba1f27c6a24c9b1bd185ceb0389df41";
    hash = "sha256-NcBWuGS54gqkhuo6Sw8yWPptFplRBlvBDAA6/9daw0U=";
  };

  patches = [ ./package-lock.patch ];

  npmDepsFetcherVersion = 2;
  npmDepsHash = "sha256-R6NLF3knxDeLOfPCoMuQBIW9cJhPb2L7QckfbLUrIbQ=";

  npmInstallFlags = [ "--omit=dev" ];

  dontNpmBuild = true;

  postInstall = ''
    cp -r $out/lib/node_modules/pi-claude-code-ui/. $out
    rm -rf $out/lib
  '';

  meta = {
    description = "Claude Code-style grouped tool rows for the Pi coding agent";
    homepage = "https://github.com/FammasMaz/pi-claude-code-ui";
    changelog = "https://github.com/FammasMaz/pi-claude-code-ui/blob/master/CHANGELOG.md";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ prince213 ];
  };
})
