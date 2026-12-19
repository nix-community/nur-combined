{
  lib,
  buildGoModule,
  fetchFromGitHub,
  nix-update-script,
}:
buildGoModule (finalAttrs: {
  pname = "oidc-tester-app";
  version = "0-unstable-2026-12-19";
  src = fetchFromGitHub {
    owner = "authelia";
    repo = "oidc-tester-app";
    rev = "47d6d6f5db1db842fbe2838f6d45307d4245e39d";
    hash = "sha256-F1hdExgvh8ByHv6Im82GMmfN+cpg7tbT3hIh/1YYbgU=";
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
