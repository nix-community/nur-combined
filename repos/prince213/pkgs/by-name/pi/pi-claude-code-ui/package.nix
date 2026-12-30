{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
}:

buildNpmPackage (finalAttrs: {
  pname = "pi-claude-code-ui";
  version = "1.1.1";

  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "FammasMaz";
    repo = "pi-claude-code-ui";
    rev = "d45f06cacbc086c49c99b52f81c2e3f0d87b0868";
    hash = "sha256-wR/ZtNELj2pWGgfC5bv/uKoTXZaNO4CAk4gJZ9Y7Ni4=";
  };

  npmDepsFetcherVersion = 2;
  npmDepsHash = "sha256-vFQRsmCil8cEKtLiBo8QsoZ4F/7Rsb02hH7zh1XOL1o=";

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
