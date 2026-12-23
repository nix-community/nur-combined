{
  lib,
  fetchFromGitHub,
  stdenvNoCC,
}:

stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "diegopetrucci-pi-fast";
  version = "0.1.17";

  __structuredAttrs = true;
  strictDeps = true;

  src = fetchFromGitHub {
    owner = "diegopetrucci";
    repo = "pi-extensions";
    rev = "62c393e7a882f71380d9488ff8b9b07b4d524a56";
    hash = "sha256-95G8ysbWCz+U0btg1kvcH3OUkXoLmn3tPjH6uHAoAa4=";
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
