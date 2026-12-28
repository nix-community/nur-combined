{
  lib,
  mkPiExtension,
}:
mkPiExtension {
  pname = "pi-claude-usage";
  version = "0.1.0";
  src = ./.;

  forceEmptyCache = true;
  npmDepsFetcherVersion = 2;
  npmDepsHash = "sha256-fgn+vE8JUTtvm9fN/jPWwUKxUtio+AbY8gN9Ry0cEf4=";

  # `npmInstallHook` expects node_modules/, even though the package has no deps
  preInstall = "mkdir node_modules/";

  meta = {
    description = "Pi extension to add a /claude-usage command";
    maintainers = with lib.maintainers; [ colinsane ];
  };
}
