{
  lib,
  stdenv,
  fetchurl,
  makeBinaryWrapper,
  nodejs,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "chrome-devtools-mcp";
  version = "1.17.0";

  src = fetchurl {
    url = "https://registry.npmjs.org/chrome-devtools-mcp/-/chrome-devtools-mcp-${finalAttrs.version}.tgz";
    hash = "sha256-wdc528GzNFveQIXM5tke1N5Md8wIDQIBln7tlBvZoAM=";
  };

  nativeBuildInputs = [
    makeBinaryWrapper
  ];

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    mkdir -p $out/lib/chrome-devtools-mcp
    cp -r ./* $out/lib/chrome-devtools-mcp/

    mkdir -p $out/bin
    for bin in chrome-devtools-mcp chrome-devtools; do
      makeWrapper ${lib.getExe nodejs} $out/bin/$bin \
        --add-flags "$out/lib/chrome-devtools-mcp/out/Default/gen/src/bin/$bin.js" \
        --prefix PATH : ${lib.makeBinPath [ nodejs ]} \
        --set CHROME_DEVTOOLS_MCP_NO_UPDATE_CHECKS 1
    done

    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    export HOME="$TMPDIR"
    "$out/bin/chrome-devtools-mcp" --version | grep -Fx '${finalAttrs.version}'
    "$out/bin/chrome-devtools" --help > /dev/null
    runHook postInstallCheck
  '';

  meta = {
    description = "Chrome DevTools MCP server for AI coding agents";
    homepage = "https://github.com/ChromeDevTools/chrome-devtools-mcp";
    license = lib.licenses.bsd3;
    maintainers = with lib.maintainers; [ natsukium ];
    mainProgram = "chrome-devtools-mcp";
  };
})
