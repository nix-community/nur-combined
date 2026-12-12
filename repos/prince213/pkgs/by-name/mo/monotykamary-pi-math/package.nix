{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
}:

buildNpmPackage (finalAttrs: {
  pname = "monotykamary-pi-math";
  version = "0.5.17";

  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "monotykamary";
    repo = "pi-math";
    rev = "6493195932f9c2ddb9b73486d04fa50928f29c55";
    hash = "sha256-qqYPr1Sr5Mgp73A+CJBNqu68UFhvW0RLzSPgMj3FetU=";
  };

  postPatch = ''
    cp ${./package-lock.json} package-lock.json
  '';

  npmDepsFetcherVersion = 2;
  npmDepsHash = "sha256-Sr0wH0xDQhyn6TOeRycldyv87tapEs8UlevVI+4ac7E=";

  npmInstallFlags = [ "--omit=dev" ];

  dontNpmBuild = true;

  postInstall = ''
    cp -r $out/lib/node_modules/@monotykamary/pi-math/. $out
    rm -rf $out/lib
  '';

  meta = {
    description = "Render LaTeX as terminal images in Pi's TUI";
    homepage = "https://github.com/monotykamary/pi-math";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ prince213 ];
  };
})
