{
  lib,
  fetchFromGitHub,
  stdenvNoCC,
}:

stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "tmustier-pi-usage-extension";
  version = "0.11.0";

  __structuredAttrs = true;
  strictDeps = true;

  src = fetchFromGitHub {
    owner = "tmustier";
    repo = "pi-extensions";
    tag = "usage-extension/v${finalAttrs.version}";
    hash = "sha256-eECEhL2Wa7sban5bVoR6N5sYaobSv8a3rYaOiFa2YJk=";
  };

  sourceRoot = "${finalAttrs.src.name}/usage-extension";

  installPhase = ''
    runHook preInstall
    cp -r . $out
    runHook postInstall
  '';

  meta = {
    description = "Usage statistics dashboard for Pi sessions";
    homepage = "https://github.com/tmustier/pi-extensions/tree/main/usage-extension";
    downloadPage = "https://github.com/tmustier/pi-extensions/releases";
    changelog = "https://github.com/tmustier/pi-extensions/blob/usage-extension/v${finalAttrs.version}/usage-extension/CHANGELOG.md";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ prince213 ];
  };
})
