{
  buildRustPackage ? rustPlatform.buildRustPackage,
  fetchFromGitHub,
  lib,
  nix-update-script,
  rustPlatform,
}:

buildRustPackage (finalAttrs: {
  pname = "pysentry";
  version = "0.5.1";

  src = fetchFromGitHub {
    owner = "nyudenkov";
    repo = "pysentry";
    rev = "v${finalAttrs.version}";
    hash = "sha256-S/uDpdL+m26u0bOOzDBreGbkmY8abIu3mKguwGB8k8I=";
  };

  cargoHash = "sha256-flzDSelRnBkGOqGTeK/H9lCB76/X17GTCCUjIWvVBlE=";

  preCheck = ''
    export HOME="$TMPDIR"

    # buildRustPackage sets an empty RUST_LOG, which overrides the -vvv that the tests pass
    unset RUST_LOG
  '';

  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--commit"
      finalAttrs.pname
    ];
  };

  meta = {
    description = "Scans your Python dependencies for known security vulnerabilities";
    mainProgram = "pysentry";
    homepage = "https://github.com/nyudenkov/pysentry";
    changelog = "https://github.com/nyudenkov/pysentry/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.mit;
    platforms = lib.platforms.all;
  };
})
