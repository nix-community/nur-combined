{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
}:

buildNpmPackage (finalAttrs: {
  pname = "monotykamary-pi-math";
  version = "0.5.18";

  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "monotykamary";
    repo = "pi-math";
    rev = "abbb97df6ca6c96b5d01d997e436b33bd02b98f0";
    hash = "sha256-h/BRfzHtHUh59+glqzgnPniIwbf49f8EIToc507fDIA=";
  };

  postPatch = ''
    cp ${./package-lock.json} package-lock.json
  '';

  npmDepsFetcherVersion = 2;
  npmDepsHash = "sha256-daJtrMiTZgOYQP4ovkg49fQEbR+tVnasZFr+P52KWYE=";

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
