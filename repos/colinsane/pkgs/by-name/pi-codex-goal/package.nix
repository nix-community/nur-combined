{
  fetchFromGitHub,
  lib,
  mkPiExtension,
  nix-update-script,
}:
mkPiExtension (finalAttrs: {
  pname = "pi-codex-goal";
  version = "0.7.30";

  src = fetchFromGitHub {
    owner = "fitchmultz";
    repo = "pi-codex-goal";
    tag = "v${finalAttrs.version}";
    hash = "sha256-H+at012M8i6gf6NKRzqmgwEBBr7haqIYNaMEtKWjf3Q=";
  };

  # cosmetic fix: Pi's dashboard would display stock pi-codex-goal under the name of "extensions"
  # instead of "pi-codex-goal". Pi renders an extension's name by taking the unique trailing path and trimming the `index.ts` part.
  # e.g. `pi-codex-goal/src/index.ts` will likely be rendered as `pi-codex-goal/src`.
  postPatch = ''
    mkdir extensions/pi-codex-goal
    mv extensions/index.ts extensions/pi-codex-goal/index.ts
    substituteInPlace extensions/pi-codex-goal/index.ts --replace-fail \
      '"../src/index.ts"' \
      '"../../src/index.ts"'
    substituteInPlace package.json --replace-fail \
      '"./extensions"' \
      '"./extensions/pi-codex-goal"'
  '';

  npmDepsFetcherVersion = 2;
  npmDepsHash = "sha256-uDtc5w3vXHD4UK8TTiCxEGlJoao2m1N0zAc4N6UlFTU=";

  dontNpmBuild = true; # package.json defines no build script

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Codex-style goal tracking and continuation for pi.";
    homepage = "https://github.com/fitchmultz/pi-codex-goal";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ colinsane ];
    platforms = lib.platforms.linux;
  };
})
