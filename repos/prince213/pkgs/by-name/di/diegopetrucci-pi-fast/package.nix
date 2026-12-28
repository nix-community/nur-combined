{
  lib,
  fetchFromGitHub,
  stdenvNoCC,
}:

stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "diegopetrucci-pi-fast";
  version = "0.1.18";

  __structuredAttrs = true;
  strictDeps = true;

  src = fetchFromGitHub {
    owner = "diegopetrucci";
    repo = "pi-extensions";
    rev = "9cceeab71ee8b1abc740c8e4f8b662888306f1b7";
    hash = "sha256-yKTjd2e9y5L48w4MSEiPIpqK4mv/EWzRJs7lxTZWgkM=";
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
