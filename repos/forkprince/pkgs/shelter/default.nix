{
  nix-update-script,
  fetchFromGitHub,
  pnpmConfigHook,
  fetchPnpmDeps,
  stdenvNoCC,
  pnpm_10,
  nodejs,
  lib,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "shelter";
  version = "0-unstable-2026-11-09";
  src = fetchFromGitHub {
    owner = "uwu";
    repo = "shelter";
    rev = "17aca708bb170d3448f9cbc8ecaaed02699224e1";
    hash = "sha256-oGIkNcftR0cC7Xf17sv6ivctoGqbAhuaupTSpHK0ERc=";
  };

  nativeBuildInputs = [
    pnpmConfigHook
    pnpm_10
    nodejs
  ];

  __structuredAttrs = true;
  strictDeps = true;

  pnpmDeps = fetchPnpmDeps {
    inherit (finalAttrs) pname version src;
    hash = "sha256-d8GGz/2aCv2YV6CIxs1vkUfjYrhzsc8LyJX2sXgelig=";
    pnpm = pnpm_10;
    fetcherVersion = 4;
  };

  buildPhase = ''
    runHook preBuild

    pnpm --filter=@uwu/shelter-ui prepare
    pnpm --filter=shelter build

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    cp -r packages/shelter/dist $out

    # The desktop injector is used by client packages (e.g. discord) to
    # chainload the original app while running the shelter bundle locally.
    mkdir -p $out/lib/shelter
    cp -r injectors/desktop/app $out/lib/shelter/injector

    runHook postInstall
  '';

  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--version=branch"
      "--version-regex=(0.*)"
    ];
  };

  meta = {
    description = "New generation Discord client mod built to be essentially bulletproof";
    homepage = "https://shelter.uwu.network/";
    license = lib.licenses.cc0;
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
    maintainers = with lib.maintainers; [Prinky];
  };
})
