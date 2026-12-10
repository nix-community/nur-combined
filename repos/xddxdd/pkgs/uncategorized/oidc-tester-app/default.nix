{
  lib,
  buildGoModule,
  fetchFromGitHub,
  nix-update-script,
}:
buildGoModule (finalAttrs: {
  pname = "oidc-tester-app";
  version = "0-unstable-2026-12-09";
  src = fetchFromGitHub {
    owner = "authelia";
    repo = "oidc-tester-app";
    rev = "fb9aae3bd1a67a84dae6660b4e42a872d7875efe";
    hash = "sha256-uYNWEo8Mpj9emf2rMCJn93Aro38fqIi502PIPu4pUpo=";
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
