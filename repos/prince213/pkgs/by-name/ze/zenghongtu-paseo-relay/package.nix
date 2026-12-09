{
  lib,
  buildGoModule,
  fetchFromGitHub,

  # nativeInstallCheckInputs
  versionCheckHook,
}:

buildGoModule (finalAttrs: {
  pname = "zenghongtu-paseo-relay";
  version = "0.5.0-unstable-2026-08-08";

  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "zenghongtu";
    repo = "paseo-relay";
    rev = "327b7d5f508d920d980c019e0f3e59205ee6052d";
    hash = "sha256-eUhF6mJMbwTxZwEXlqDqMkUEqu1f3j9o7cAg1M6qQbQ=";
  };

  vendorHash = "sha256-0Qxw+MUYVgzgWB8vi3HBYtVXSq/btfh4ZfV/m1chNrA=";

  env.CGO_ENABLED = 0;

  ldflags = [
    "-s"
    "-X main.version=v${finalAttrs.version}"
  ];

  doInstallCheck = true;
  nativeInstallCheckInputs = [ versionCheckHook ];

  meta = {
    description = "Lightweight self-hosted relay server for Paseo";
    homepage = "https://github.com/zenghongtu/paseo-relay";
    downloadPage = "https://github.com/zenghongtu/paseo-relay/releases";
    changelog = "https://github.com/zenghongtu/paseo-relay/blob/main/CHANGELOG.md";
    license = lib.licenses.agpl3Only;
    maintainers = with lib.maintainers; [ prince213 ];
    mainProgram = "paseo-relay";
  };
})
