{
  lib,
  buildGoModule,
  fetchFromGitHub,
  nix-update-script,
}:
buildGoModule (finalAttrs: {
  pname = "oidc-tester-app";
  version = "0-unstable-2026-12-04";
  src = fetchFromGitHub {
    owner = "authelia";
    repo = "oidc-tester-app";
    rev = "7b27f4c465c85b7e9a9e4e7d1f9d594da8f806e6";
    hash = "sha256-BSvV3FmgELdsj1Y3dDamfJiJnBTGp4mOmhiWOopAucA=";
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
