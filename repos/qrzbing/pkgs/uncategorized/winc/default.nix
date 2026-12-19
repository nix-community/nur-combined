{
  lib,
  stdenv,
  sources,
  dpkg,
  autoPatchelfHook,
  makeWrapper,
  fontconfig,
  libxkbcommon,
  libx11,
  libxcb,
  libxcursor,
  libxi,
  libxrandr,
  wayland,
  git,
  openssh,
  xdg-utils,
}:

let
  source =
    sources.${stdenv.hostPlatform.system}
      or (throw "Unsupported system: ${stdenv.hostPlatform.system}");
in
stdenv.mkDerivation (finalAttrs: {
  pname = "winc";
  # Keep version evaluable on unsupported systems so check-meta formats its error cleanly.
  version = (sources.${stdenv.hostPlatform.system} or sources.x86_64-linux).version;
  inherit (source) src;

  nativeBuildInputs = [
    dpkg
    autoPatchelfHook
    makeWrapper
  ];
  buildInputs = [ stdenv.cc.cc.lib ];
  # Winit and the font renderer load these libraries with dlopen.
  runtimeDependencies = map lib.getLib [
    fontconfig
    libxkbcommon
    libx11
    libxcb
    libxcursor
    libxi
    libxrandr
    wayland
  ];

  dontUnpack = true;
  dontBuild = true;
  # Remote server payloads must retain their upstream bytes for other hosts.
  dontStrip = true;
  dontPatchELF = true;
  dontAutoPatchelf = true;

  installPhase = ''
    runHook preInstall
    dpkg-deb --extract "$src" unpacked
    mkdir -p "$out"
    cp -r unpacked/usr/. "$out/"
    substituteInPlace "$out/share/applications/"*.desktop \
      "$out/share/kio/servicemenus/"*.desktop \
      "$out/share/nemo/actions/"*.nemo_action \
      --replace-fail 'Exec=winc' "Exec=$out/bin/winc"
    runHook postInstall
  '';

  postFixup = ''
    autoPatchelf "$out/bin"
    wrapProgram "$out/bin/winc" \
      --prefix PATH : "${
        lib.makeBinPath [
          git
          openssh
          xdg-utils
        ]
      }"
  '';

  passthru.nvfetcherSources = lib.mapAttrsToList (_: s: s.pname) sources;

  meta = {
    description = "Desktop code and text editor built with Rust and its own rendering engine";
    homepage = "https://github.com/DEEIX-AI/Winc";
    changelog = "https://github.com/DEEIX-AI/Winc/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.gpl3Plus;
    platforms = lib.attrNames sources;
    mainProgram = "winc";
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
