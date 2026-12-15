/**
  Infisical agent-vault (https://github.com/Infisical/agent-vault, MIT; the
  repo has no ee/ code): an HTTP credential proxy that adds secrets to an
  agent's requests so the agent only holds placeholders.

  Built from source with an empty posthogAPIKey, which turns its PostHog
  telemetry off (release binaries embed Infisical's key).
*/
{
  lib,
  buildGoModule,
  buildNpmPackage,
  fetchFromGitHub,
  nodejs_24,
}: let
  version = "0.40.2";
  src = fetchFromGitHub {
    owner = "Infisical";
    repo = "agent-vault";
    rev = "v${version}";
    hash = "sha256-jpm/wlWzKaBUfNDvBPxYmkZrPmdcpXYHeFLjN4T+bZ4=";
  };
  web = (buildNpmPackage.override {nodejs = nodejs_24;}) {
    pname = "agent-vault-web";
    inherit version src;
    sourceRoot = "${src.name}/web";
    /**
      Vite writes to ../internal/server/webdist, outside sourceRoot.
    */
    postUnpack = ''chmod -R u+w "$sourceRoot/../internal/server"'';
    npmDepsHash = "sha256-Pr03Z2K5QFl+1L/kfUfE9tO+lD/4xobYuOHllIMaEbU=";
    installPhase = ''
      runHook preInstall
      cp -r ../internal/server/webdist "$out"
      runHook postInstall
    '';
  };
in
  buildGoModule {
    pname = "agent-vault";
    inherit version src;
    vendorHash = "sha256-47mEjrcXfrEgicgiu4CABnY2yuwTSy3iNya5yEI5nts=";
    subPackages = ["."];
    env.CGO_ENABLED = 0;
    preBuild = ''
      rm -rf internal/server/webdist
      cp -r ${web} internal/server/webdist
    '';
    ldflags = [
      "-s"
      "-w"
      "-X github.com/Infisical/agent-vault/cmd.version=v${version}"
      "-X github.com/Infisical/agent-vault/cmd.posthogAPIKey="
    ];
    doCheck = false;
    meta = {
      description = "HTTP credential proxy and vault for AI agents";
      homepage = "https://github.com/Infisical/agent-vault";
      license = lib.licenses.mit;
      mainProgram = "agent-vault";
      maintainers = with lib.maintainers; [ akshatagarwl ];
    };
  }
