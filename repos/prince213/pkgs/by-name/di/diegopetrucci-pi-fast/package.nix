{
  lib,
  fetchFromGitHub,
  stdenvNoCC,
}:

stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "diegopetrucci-pi-fast";
  version = "0.1.16";

  __structuredAttrs = true;
  strictDeps = true;

  src = fetchFromGitHub {
    owner = "diegopetrucci";
    repo = "pi-extensions";
    rev = "de1c881c228c8a9e87ab5ba90795c10536253632";
    hash = "sha256-E1/4WasrNCC3qN2aMdhDg9PjWCPWsNWdki7LK4VOP3E=";
  };

  sourceRoot = "${finalAttrs.src.name}/extensions/fast";

  installPhase = ''
    runHook preInstall
    cp -r . $out
    runHook postInstall
  '';

  meta = {
    description = "Pi extension that toggles Fast mode for supported OpenAI and Anthropic models";
    homepage = "https://github.com/diegopetrucci/pi-extensions/tree/main/extensions/fast";
    changelog = "https://github.com/diegopetrucci/pi-extensions/blob/main/extensions/fast/CHANGELOG.md";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ prince213 ];
  };
})
