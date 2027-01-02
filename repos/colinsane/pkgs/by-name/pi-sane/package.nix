{
  lib,
  mkPiExtension,
  pi-coding-agent,
  typescript,
  writableTmpDirAsHomeHook,
}:
mkPiExtension {
  pname = "pi-sane";
  version = "0.1.0";
  src = ./.;

  npmDeps = null;
  npmConfigHook = writableTmpDirAsHomeHook;

  nativeCheckInputs = [
    typescript
  ];

  postConfigure = ''
    pi_monorepo=${pi-coding-agent}/lib/node_modules/pi-monorepo
    npm install \
      --no-save \
      --no-bin-links \
      "$pi_monorepo" \
      "$pi_monorepo/node_modules/@earendil-works/pi-agent-core" \
      "$pi_monorepo/node_modules/@earendil-works/pi-ai"
  '';

  # N.B.: checkPhase, not installCheckPhase: npmInstallHook prunes
  # devDependencies during installPhase, which would remove the type packages.
  checkPhase = ''
    runHook preCheck
    tsc
    runHook postCheck
  '';

  doCheck = true;

  meta = {
    description = "Pi extension for quality-of-life preferences";
    maintainers = with lib.maintainers; [ colinsane ];
  };
}
