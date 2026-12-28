{
  fetchFromGitHub,
  lib,
  mkPiExtension,
  nix-update-script,
}:
mkPiExtension (finalAttrs: {
  pname = "pi-subagents";
  version = "0.91.0";

  src = fetchFromGitHub {
    owner = "nicobailon";
    repo = "pi-subagents";
    tag = "v${finalAttrs.version}";
    hash = "sha256-OuqiWwfX6fuO5z1Bfimtv2mIvp8nAeCdeSPVGcCB+UE=";
  };

  # fix `pi config` to render this as `pi-subagents` instead of `pi-subagents/index.ts`
  postPatch = ''
    substituteInPlace package.json \
      --replace-fail '"./index.ts"'  '"./"' \
  '';

  npmDepsFetcherVersion = 2;
  npmDepsHash = "sha256-HL4t4neUB8o0n+rY4XGwb3AOvGPKT2mGIpsCSZy68ko=";

  dontNpmBuild = true; # package.json defines no build script

  postInstall = ''
    # the binary is an "installer", not useful.
    rm $out/bin/pi-subagents
    rmdir $out/bin
  '';

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Pi extension for delegating tasks to subagents with chains, parallel execution, and TUI clarification";
    homepage = "https://github.com/nicobailon/pi-subagents";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ colinsane ];
    platforms = lib.platforms.linux;
  };
})
