{ lib, stdenvNoCC, fetchurl, zstd, bash, bubblewrap, coreutils, python3 }:

stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "accessimind-reader-preview";
  version = "1.1.4";

  src = fetchurl {
    url = "https://github.com/sarperarikan/AccessiMind-OS/releases/download/reader-v${finalAttrs.version}-touchwiz-preview/accessimind-reader-preview-${finalAttrs.version}-linux-x86_64.tar.zst";
    hash = "sha256-PcBRs4GXMzZppUbZeHa2wFi5qqEp3Vir1oa+ha8yHWY=";
  };

  nativeBuildInputs = [ zstd ];
  dontBuild = true;
  # Keep the vendor's private runtime intact. It is mounted by its own launcher.
  dontFixup = true;

  installPhase = ''
    runHook preInstall
    target="$out/libexec/accessimind-reader-preview"
    mkdir -p "$out/bin" "$target" "$out/share/applications"
    mv app pulse start nix docs autostart.py default-*.ini "$target/"
    substituteInPlace "$target/start" \
      --replace-fail '#!/usr/bin/env bash' '#!${bash}/bin/bash
    export PATH="${lib.makeBinPath [ coreutils bubblewrap python3 ]}:$PATH"' \
      --replace-fail 'bwrap --ro-bind / / -- /bin/true' 'bwrap --ro-bind / / -- ${coreutils}/bin/true' \
      --replace-fail '"''${runner[@]}" /bin/test -x "$app/bin/linda"' 'test -x "$here$app/bin/linda"'
    ln -s "$target/start" "$out/bin/accessimind-reader-preview"
    install -Dm644 ${./accessimind-reader-preview.desktop} "$out/share/applications/accessimind-reader-preview.desktop"
    runHook postInstall
  '';

  meta = {
    description = "Linux screen reader with speech, braille and TouchWiz navigation";
    homepage = "https://github.com/sarperarikan/AccessiMind-OS";
    license = lib.licenses.gpl2Plus;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "accessimind-reader-preview";
  };
})
