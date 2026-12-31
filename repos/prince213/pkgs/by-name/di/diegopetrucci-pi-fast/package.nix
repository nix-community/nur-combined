{
  lib,
  fetchFromGitHub,
  stdenvNoCC,
}:

stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "diegopetrucci-pi-fast";
  version = "0.1.19";

  __structuredAttrs = true;
  strictDeps = true;

  src = fetchFromGitHub {
    owner = "diegopetrucci";
    repo = "pi-extensions";
    rev = "67800a625462f93fd35dcbb0ab0a2208b702037b";
    hash = "sha256-yNauyo5IE3Ap/GFnbUZYOs1iFU0sJx8md1divrkHX8k=";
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
