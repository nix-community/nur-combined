{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  glibc,
}:

let
  version = "2.1.341";

  sources = {
    x86_64-linux = {
      arch = "linux-x64";
      hash = "sha256-4v6GYPDkckMX+wjP1myQ3oxv0bGIVxDsQ+EbMIshA2U=";
    };
    aarch64-linux = {
      arch = "linux-arm64";
      hash = "sha256-14RSA+B9cSHhfqpaAPBOUAnRM5pR35c/s/bMg3Cq7BQ=";
    };
  };

  source =
    sources.${stdenv.hostPlatform.system}
      or (throw "claude-code is not packaged for ${stdenv.hostPlatform.system}");
in
stdenv.mkDerivation {
  pname = "claude-code";
  inherit version;

  src = fetchurl {
    url = "https://registry.npmjs.org/@anthropic-ai/claude-code-${source.arch}/-/claude-code-${source.arch}-${version}.tgz";
    inherit (source) hash;
  };

  nativeBuildInputs = [ autoPatchelfHook ];
  buildInputs = [ glibc ];

  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 claude "$out/bin/claude"
    runHook postInstall
  '';

  meta = {
    description = "Anthropic Claude Code CLI (native binary distributed via npm)";
    homepage = "https://code.claude.com/";
    license = lib.licenses.unfree;
    mainProgram = "claude";
    platforms = builtins.attrNames sources;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    maintainers = [ ];
  };
}