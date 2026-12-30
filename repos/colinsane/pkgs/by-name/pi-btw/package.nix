{
  fetchFromGitHub,
  lib,
  mkPiExtension,
  nix-update-script,
}:
mkPiExtension (finalAttrs: {
  pname = "pi-btw";
  version = "0.11.1";

  src = fetchFromGitHub {
    owner = "dbachelder";
    repo = "pi-btw";
    tag = "v${finalAttrs.version}";
    hash = "sha256-Y1gyQgH0oXDiiVkW07WU5KNvSjgIU2037FGVvWYkD+s=";
  };

  npmDepsFetcherVersion = 2;
  npmDepsHash = "sha256-1Z6dRVhJQJbUHCrHSF4qfqu2djA1i5jlObBwcpzAr2U=";

  dontNpmBuild = true; # package.json defines no build script

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Pi extension for parallel side conversations with /btw";
    homepage = "https://github.com/dbachelder/pi-btw";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ colinsane ];
    platforms = lib.platforms.linux;
  };
})
