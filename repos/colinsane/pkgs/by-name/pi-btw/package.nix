{
  fetchFromGitHub,
  lib,
  mkPiExtension,
  nix-update-script,
}:
mkPiExtension (finalAttrs: {
  pname = "pi-btw";
  version = "0.12.0";

  src = fetchFromGitHub {
    owner = "dbachelder";
    repo = "pi-btw";
    tag = "v${finalAttrs.version}";
    hash = "sha256-gpHnQKmtcqNc9U1YpdXy9MB8mrOoVWgkOQPykbAmy3Y=";
  };

  npmDepsFetcherVersion = 2;
  npmDepsHash = "sha256-9F3IeDG+VemY7OVYok5oh5tXE0hIp11fyyPl6tyxaFw=";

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
