{
  lib,
  stdenvNoCC,
  callPackage,
  fetchFromGitHub,
  bun,
  jq,
  wrapGAppsHook3,
  makeWrapper,
  removeReferencesTo,
  glib-networking,
  gtk3,
  curl,
}:

let
  sources = lib.importJSON ./sources.json;
  inherit (sources) version;
  vscodeVersion = lib.versions.pad 3 version;

  src = fetchFromGitHub {
    inherit (sources.rscode)
      owner
      repo
      rev
      hash
      ;
  };

  vscodeSrc = fetchFromGitHub {
    inherit (sources.vscode)
      owner
      repo
      rev
      hash
      ;
  };

  common = {
    inherit
      src
      version
      vscodeSrc
      vscodeVersion
      ;
  };

  libghostty-vt = callPackage ./libghostty-vt.nix {
    inherit sources;
  };

  rust-app = callPackage ./rust-app.nix (
    common
    // {
      inherit libghostty-vt meta;
    }
  );

  resources = callPackage ./resources.nix common;
  
  meta = {
    description = "VSCode rebuilt in Rust";
    homepage = "https://github.com/rokartur/rscode";
    license = lib.licenses.asl20;
    platforms = [ "x86_64-linux" "aarch64-linux" ];
    sourceProvenance = with lib.sourceTypes; [ fromSource ];
    maintainers = with lib.maintainers; [ johnrtitor ];
    mainProgram = "rscode";
  };
in
stdenvNoCC.mkDerivation {
  pname = "rscode";
  inherit version src meta;

  dontUnpack = true;
  dontWrapGApps = true;

  disallowedReferences = [ vscodeSrc ];

  nativeBuildInputs = [
    jq
    makeWrapper
    removeReferencesTo
    wrapGAppsHook3
  ];

  buildInputs = [
    gtk3
    glib-networking
  ];

  installPhase = ''
    runHook preInstall

    bin="$out/lib/rscode"
    app="$bin/resources/app"
    cli="$bin/bin/rscode"

    install -Dm644 "$src/port/AppIcon.png" "$out/share/icons/hicolor/512x512/apps/rscode.png"
    mkdir -p "$out/share/applications" "$bin" "$app" "$out/bin" "$(dirname "$cli")"

    substitute ${vscodeSrc}/resources/linux/code.desktop "$out/share/applications/com.rokartur.rscode.desktop" \
      --replace-fail '@@NAME_LONG@@' RSCode \
      --replace-fail '@@DESKTOP_NAME@@' com.rokartur.rscode \
      --replace-fail '@@NAME@@' rscode \
      --replace-fail '@@EXEC@@' rscode \
      --replace-fail '@@ICON@@' rscode

    install -Dm755 ${rust-app}/bin/rscode "$bin/rscode"
    install -m755 ${bun}/bin/bun "$bin/bun"

    cp -R ${resources}/. "$app/"
    chmod -R u+w "$app"
    if [ -f ${rust-app}/share/notices.txt ]; then
      cat ${rust-app}/share/notices.txt >> "$app/ThirdPartyNotices.txt"
    fi

    substitute ${vscodeSrc}/resources/linux/bin/code.sh "$cli" \
      --replace-fail '@@APPNAME@@' rscode \
      --replace-quiet '@@NAME@@' rscode \
      --replace-quiet '@@PRODNAME@@' RSCode
    chmod +x "$cli"
    ln -s "$cli" "$out/bin/rscode"

    runHook postInstall
  '';

  postFixup = ''
    # Drop the build-time VSCODE_SRC path baked into .rodata by dev-only fallbacks
    # so the 368.5 MiB vscodeSrc tree isn't retained in the runtime closure.
    remove-references-to -t ${vscodeSrc} "$out/lib/rscode/rscode"

    wrapGApp "$out/lib/rscode/rscode" \
      --suffix PATH : ${lib.makeBinPath [ curl ]}
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    export HOME="$TMPDIR/rscode-test"
    mkdir -p "$HOME"
    "$out/bin/rscode" --version | grep -F '${version}'
    "$out/bin/rscode" --list-extensions
    test -s "$out/lib/rscode/resources/app/extensions/typescript-language-features/out/tsrs.js"
    jq -e '.version == "${vscodeVersion}" and .updateUrl == null' "$out/lib/rscode/resources/app/product.json"
    runHook postInstallCheck
  '';

  passthru = {
    inherit
      libghostty-vt
      rust-app
      resources
      vscodeSrc
      vscodeVersion
      ;
    updateScript = ./update.sh;
  };
}
