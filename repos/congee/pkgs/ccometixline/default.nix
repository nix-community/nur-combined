{
  lib,
  rustPlatform,
  fetchFromGitHub,
  versionCheckHook,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "ccometixline";
  version = "2.0.1";

  src = fetchFromGitHub {
    owner = "Haleclipse";
    repo = "CCometixLine";
    tag = "v${finalAttrs.version}";
    hash = "sha256-tzEo+8M86C6EdN31rDVqt8+SCYqeEXRCVFsbtbW41XY=";
  };

  cargoHash = "sha256-dTsuyklpaiYqp5Rq1Q7YUBrmQUH42ve2UY+MwUqF7Ek=";

  # Expects the source tree to be a git checkout; the fetched tarball isn't.
  checkFlags = [ "--skip=git::tests::detects_repositories_without_spawning_git" ];

  # Upstream's npm package installs the binary as `ccline`, the name its docs
  # and its own settings check use.
  postInstall = ''
    ln -s ccometixline $out/bin/ccline
  '';

  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = true;

  meta = {
    description = "Claude Code status line written in Rust";
    homepage = "https://github.com/Haleclipse/CCometixLine";
    changelog = "https://github.com/Haleclipse/CCometixLine/blob/v${finalAttrs.version}/CHANGELOG.md";
    license = lib.licenses.mit;
    mainProgram = "ccline";
  };
})
