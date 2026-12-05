{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  gjs,
  glib,
  nix-update-script,
  runCommand,
}:

stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "spin-my-screen";
  version = "0-unstable-2026-12-05";

  src = fetchFromGitHub {
    owner = "codgician";
    repo = "spin-my-screen";
    rev = "63e6cd709139d0f1bf6f3419091db0fa980aae03";
    hash = "sha256-l2V4wVM1SQiT3Zc3MWGxbqpMF0f6y7QclF6n/9dGCyI=";
  };

  strictDeps = true;

  nativeBuildInputs = [ glib ];
  nativeCheckInputs = [ gjs ];

  dontConfigure = true;
  dontBuild = true;

  doCheck = true;
  checkPhase = ''
    runHook preCheck
    glib-compile-schemas --strict --dry-run schemas
    gjs -m tests/run.js
    runHook postCheck
  '';

  installPhase = ''
    runHook preInstall

    dir="$out/share/gnome-shell/extensions/${finalAttrs.passthru.extensionUuid}"
    mkdir -p "$dir/schemas"

    install -Dm644 metadata.json "$dir/metadata.json"
    cp -r src/. "$dir/"
    install -Dm644 schemas/*.gschema.xml "$dir/schemas/"
    glib-compile-schemas --strict "$dir/schemas"

    runHook postInstall
  '';

  passthru = {
    extensionUuid = "spin-my-screen@codgician.me";
    extensionPortalSlug = "spin-my-screen";

    updateScript = nix-update-script {
      extraArgs = [
        "--version"
        "branch=main"
      ];
    };

    tests.installed-layout = runCommand "spin-my-screen-installed-layout" { } ''
      ext="${finalAttrs.finalPackage}/share/gnome-shell/extensions/${finalAttrs.passthru.extensionUuid}"
      test -f "$ext/metadata.json"
      test -f "$ext/extension.js"
      test -f "$ext/prefs.js"
      test -f "$ext/prefs/previewWidget.js"
      test -f "$ext/schemas/gschemas.compiled"
      test ! -e "$ext/preview"
      test ! -e "$ext/tests"
      test ! -e "$ext/AGENTS.md"
      grep -Fq '"${finalAttrs.passthru.extensionUuid}"' "$ext/metadata.json"
      grep -Fq '"unlock-dialog"' "$ext/metadata.json"
      touch "$out"
    '';
  };

  meta = {
    description = "Smooth, customizable screen rotation animations for GNOME Shell";
    homepage = "https://github.com/codgician/spin-my-screen";
    license = lib.licenses.gpl3Plus;
    sourceProvenance = with lib.sourceTypes; [ fromSource ];
    platforms = lib.platforms.linux;
    maintainers = with lib.maintainers; [ codgician ];
  };
})
