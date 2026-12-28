{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
}:

buildNpmPackage (finalAttrs: {
  pname = "pi-claude-code-ui";
  version = "1.0.119";

  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "FammasMaz";
    repo = "pi-claude-code-ui";
    rev = "ac47056c18338aefa07c125caf32a4e0d508462e";
    hash = "sha256-0AvCwU78rCgUNy5UXUYiw6HuWPUHwemKnkEmAmt1dsg=";
  };

  patches = [ ./package-lock.patch ];

  npmDepsFetcherVersion = 2;
  npmDepsHash = "sha256-a6efkhaJAn8z5QvHdnyZQpdXfXg03XOyu1Dp+GIPClk=";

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
