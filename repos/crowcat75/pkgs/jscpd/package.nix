{
  lib,
  stdenvNoCC,
  stdenv,
  fetchurl,
  autoPatchelfHook,
}:

stdenvNoCC.mkDerivation rec {
  pname = "jscpd";
  version = "5.4.3";

  # Upstream distributes a prebuilt GNU/Linux x64 executable.
  src = fetchurl {
    url = "https://github.com/kucherenko/jscpd/releases/download/v${version}/jscpd-linux-x64-gnu.tar.gz";
    hash = "sha256-oZ1xkzGyGgR6dTf5glZtq89tbl9RWBw7gNnEIJecySw=";
  };

  sourceRoot = ".";

  nativeBuildInputs = [
    autoPatchelfHook
  ];

  buildInputs = [
    stdenv.cc.cc.lib
  ];

  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;

  installPhase = ''
    runHook preInstall

    mapfile -d "" -t binaries < <(
      find . -type f -name jscpd -print0
    )

    if [ "''${#binaries[@]}" -ne 1 ]; then
      echo "Expected exactly one jscpd binary" >&2
      exit 1
    fi

    install -Dm755 "''${binaries[0]}" "$out/bin/jscpd"

    install -Dm644 LICENSE "$out/share/licenses/jscpd/LICENSE"

    runHook postInstall
  '';

  meta = {
    description = "Copy/paste detector for source code";
    homepage = "https://jscpd.dev/";
    license = lib.licenses.mit;
    platforms = [ "x86_64-linux" ];
    mainProgram = "jscpd";
  };
}
