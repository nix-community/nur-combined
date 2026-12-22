{
  lib,
  stdenvNoCC,
  fetchurl,
  dpkg,
  autoPatchelfHook,
  makeWrapper,
  gtk3,
  webkitgtk_4_1,
  libappindicator,
  openssl,
  glib,
  libgcc,
  libx11,
}: let
  pname = "antigravity-tools-bin";
  sources = lib.importJSON ./sources.json;
  inherit (sources) version;
  runtimeLibs = [
    gtk3
    webkitgtk_4_1
    libappindicator
    openssl
    glib
    libgcc
    libx11
  ];
  src = fetchurl {
    url = "https://github.com/lbjlaq/Antigravity-Manager/releases/download/v${version}/Antigravity.Tools_${version}_amd64.deb";
    inherit (sources) hash;
  };
in
  stdenvNoCC.mkDerivation {
    inherit pname version src;

    nativeBuildInputs = [
      dpkg
      autoPatchelfHook
      makeWrapper
    ];

    buildInputs = runtimeLibs;

    unpackPhase = ''
      runHook preUnpack
      mkdir -p extracted
      dpkg-deb -x $src extracted
      runHook postUnpack
    '';

    sourceRoot = "extracted";

    installPhase = ''
      runHook preInstall

      install -d "$out/bin" "$out/lib" "$out/share/applications" "$out/share/licenses/antigravity-tools-bin"

      if [ -d "usr/local" ]; then
        cp -a usr/local/. "$out/"
      elif [ -d "usr" ]; then
        cp -a usr/. "$out/"
      fi

      for exe in $(find "$out/bin" -maxdepth 1 -type f -executable); do
        wrapProgram "$exe" --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath runtimeLibs}"
      done

      runHook postInstall
    '';

    meta = with lib; {
      description = "Professional Antigravity Account Manager & Switcher";
      homepage = "https://github.com/lbjlaq/Antigravity-Manager";
      license = licenses.cc-by-nc-sa-40;
      sourceProvenance = with sourceTypes; [binaryNativeCode];
      platforms = ["x86_64-linux"];
      maintainers = [(import ../maintainer.nix)];
    };
  }
