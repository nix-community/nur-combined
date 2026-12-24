{
  lib,
  buildGoModule,
  fetchFromGitHub,
  nix-update-script,
}:
buildGoModule (finalAttrs: {
  pname = "oidc-tester-app";
  version = "0-unstable-2026-12-23";
  src = fetchFromGitHub {
    owner = "authelia";
    repo = "oidc-tester-app";
    rev = "6f493f8433a14df507ca927dda785a4465379e3f";
    hash = "sha256-XgBcnv0ww5L4D8W/8f7dPeLORGiypAlvAqthtBB6r+M=";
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
