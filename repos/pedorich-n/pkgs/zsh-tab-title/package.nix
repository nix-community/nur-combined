{
  stdenvNoCC,
  fetchFromGitHub,
  nix-update-script,
  lib,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "zsh-tab-title";
  version = "3.4.0-unstable-2026-05-28";

  src = fetchFromGitHub {
    owner = "trystan2k";
    repo = "zsh-tab-title";
    rev = "2f49c67742faa31a889c1caa9356746857f5c289";
    hash = "sha256-LJS52CXzSkL9aPzfMc/6aUbiaXRd6IvT6E2j0uxnO9w=";
  };

  dontBuild = true;

  installPhase = ''
    runHook preInstall

    install -Dm644 zsh-tab-title.plugin.zsh $out/share/zsh/plugins/zsh-tab-title/zsh-tab-title.plugin.zsh

    runHook postInstall
  '';

  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--flake"
      "--version=branch"
    ];
  };

  meta = {
    description = "Zsh plugin to set the terminal tab title according to current directory or running process";
    homepage = "https://github.com/trystan2k/zsh-tab-title";
    license = lib.licenses.mit;
    platforms = lib.platforms.unix;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
  };
})
