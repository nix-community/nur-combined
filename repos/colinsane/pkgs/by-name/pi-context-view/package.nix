{
  fetchFromGitHub,
  fetchPnpmDeps,
  lib,
  mkPiExtension,
  nix-update-script,
  pnpm,
  pnpmConfigHook,
}:
mkPiExtension (finalAttrs: {
  pname = "pi-context-view";
  version = "0.11.1";

  src = fetchFromGitHub {
    owner = "dimk90";
    repo = "pi-context-view";
    tag = "v${finalAttrs.version}";
    hash = "sha256-XcU5e9vy4onRZwJ7uGiM1cIVGjaKe08AlmoXUFPr9NI=";
  };

  npmDeps = null;
  pnpmDeps = fetchPnpmDeps {
    inherit (finalAttrs)
      pname
      version
      src
      ;
    inherit pnpm;
    fetcherVersion = 4;
    hash = "sha256-IPZ53xtG98ZaPUQeKgQ3DxxZZqrEWxVl+NbMiEvntho=";
  };
  npmConfigHook = pnpmConfigHook;

  nativeBuildInputs = [
    pnpm
  ];

  dontNpmBuild = true; # package.json defines no build script
  dontNpmPrune = true;

  passthru.updateScript = nix-update-script {
    extraArgs = [ "--custom-dep=pnpmDeps" ];
  };

  meta = {
    description = "Pi extension to visualize context usage and inspect the hidden parts: base prompt, tools defs, and extension injections";
    homepage = "https://github.com/dimk90/pi-context-view";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ colinsane ];
    platforms = lib.platforms.linux;
  };
})
