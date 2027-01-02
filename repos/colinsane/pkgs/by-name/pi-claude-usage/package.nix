{
  lib,
  mkPiExtension,
  writableTmpDirAsHomeHook,
}:
mkPiExtension {
  pname = "pi-claude-usage";
  version = "0.1.0";
  src = ./.;

  npmDeps = null;
  npmConfigHook = writableTmpDirAsHomeHook;

  # `npmInstallHook` expects node_modules/, even though the package has no deps
  preInstall = "mkdir node_modules/";

  meta = {
    description = "Pi extension to add a /claude-usage command";
    maintainers = with lib.maintainers; [ colinsane ];
  };
}
