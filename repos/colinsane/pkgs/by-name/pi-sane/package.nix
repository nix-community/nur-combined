{
  lib,
  mkPiExtension,
}:
mkPiExtension {
  pname = "pi-sane";
  version = "0.1.0";
  src = ./.;

  forceEmptyCache = true;
  npmDepsFetcherVersion = 2;
  npmDepsHash = "sha256-va0g9Bm+2fP/n9mPaABQpAkfJQFOrYeEpslQN9sJtZc=";

  # `npmInstallHook` expects node_modules/, even though the package has no deps
  preInstall = "mkdir node_modules/";

  meta = {
    description = "Pi extension for quality-of-life preferences";
    maintainers = with lib.maintainers; [ colinsane ];
  };
}
