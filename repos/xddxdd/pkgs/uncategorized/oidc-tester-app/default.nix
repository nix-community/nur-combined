{
  lib,
  buildGoModule,
  fetchFromGitHub,
  nix-update-script,
}:
buildGoModule (finalAttrs: {
  pname = "oidc-tester-app";
  version = "0-unstable-2026-12-07";
  src = fetchFromGitHub {
    owner = "authelia";
    repo = "oidc-tester-app";
    rev = "ab82b33da8f057f1d89ba39d6eb3ac2e7a681cb5";
    hash = "sha256-9phVdEPzmGx0Qu7cI2xADK2EF9nlG8Pw3wWu+TfIahQ=";
  };
  __structuredAttrs = true;
  strictDeps = true;
  vendorHash = "sha256-8M7BK0AJc8Mw+av7Q8ttwkYcsFnGNwZLsm/ikZSDvio=";

  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--version"
      "branch"
    ];
  };
  meta = {
    maintainers = with lib.maintainers; [ xddxdd ];
    description = "OpenID Connect relying party web application for testing OIDC providers such as Authelia";
    homepage = "https://github.com/authelia/oidc-tester-app";
    license = lib.licenses.mit;
    mainProgram = "oidc-tester-app";
  };
})
