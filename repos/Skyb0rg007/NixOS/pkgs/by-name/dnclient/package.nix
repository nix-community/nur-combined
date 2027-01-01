{
  lib,
  fetchurl,
  stdenvNoCC,
  versionCheckHook,
}:
let
  sources = lib.importJSON ./sources.json;

  inherit (stdenvNoCC) hostPlatform;

  isSoftFloat = hostPlatform.gcc.float or (hostPlatform.parsed.abi.float or "hard") == "soft";

  upstreamPlatforms = {
    "x86_64-linux" = "linux/amd64";
    "aarch64-linux" = "linux/arm64";
    "i686-linux" = "linux/386";
    "armv5tel-linux" = "linux/arm-5";
    "armv6l-linux" = "linux/arm-6";
    "armv7l-linux" = "linux/arm-7";
    "mips-linux" = if isSoftFloat then "linux/mips-softfloat" else "linux/mips";
    "mipsel-linux" = if isSoftFloat then "linux/mipsle-softfloat" else "linux/mipsle";
    "mips64-linux" = "linux/mips64";
    "mips64el-linux" = "linux/mips64le";
    "powerpc64le-linux" = "linux/ppc64le";
    "riscv64-linux" = "linux/riscv64";
    "x86_64-freebsd" = "freebsd/amd64";
    "aarch64-freebsd" = "freebsd/arm64";
    "aarch64-darwin" = "macos";
  };

  upstreamPlatform =
    upstreamPlatforms.${hostPlatform.system}
      or (throw "dnclient: unsupported platform ${hostPlatform.system}");
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "dnclient";
  inherit (sources) version;
  __structuredAttrs = true;
  strictDeps = true;

  src = fetchurl {
    url = "https://dl.defined.net/stable/binaries/dnclient/v${finalAttrs.version}/${upstreamPlatform}/dnclient";
    hash = sources.hashes.${upstreamPlatform};
  };

  dontUnpack = true;
  dontConfigure = true;
  dontBuild = true;
  dontStrip = true; # Stripping invalidates the macos code signature

  installPhase = ''
    runHook preInstall
    install -Dm755 "$src" "$out/bin/dnclient"
    runHook postInstall
  '';

  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = true;
  versionCheckProgramArg = "version";

  passthru.updateScript = [ ./update.sh ];

  meta = {
    description = "Client for Defined Networking managed Nebula overlay networks";
    homepage = "https://www.defined.net/";
    downloadPage = "https://www.defined.net/downloads/";
    changelog = "https://docs.defined.net/dnclient-changelog/";
    license = lib.licenses.unfree;
    mainProgram = "dnclient";
    platforms = builtins.attrNames upstreamPlatforms;
    maintainers = [ lib.maintainers.skyesoss ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
