{
  lib,
  stdenvNoCC,
  fetchurl,
}:
let
  # the bridge refuses any codex release it hasn't audited (see peerDependencies)
  codexVersion = "0.166.0";
  codexPlatforms = {
    x86_64-linux = {
      npm = "linux-x64";
      triple = "x86_64-unknown-linux-musl";
      hash = "sha512-CxDm3+D1cpbGJeHrdzINoG+3wn9BVncP4qpZaaNYkxe8iPtRJOYyCJnnPoVjWRIBvI9vPKbRoifsMSA5xDaUpw==";
    };
    aarch64-linux = {
      npm = "linux-arm64";
      triple = "aarch64-unknown-linux-musl";
      hash = "sha512-w0ScAsBr9aZKtIFrh6HN6KU2yjKKeSCzYfbb7DB0Ccj4BYPzeZtUeQprbycLCwuX3AFQdbdjapmLho2iot74jQ==";
    };
  };
  plat =
    codexPlatforms.${stdenvNoCC.hostPlatform.system}
      or (throw "pi-codex-bridge: unsupported system ${stdenvNoCC.hostPlatform.system}");
  codex = stdenvNoCC.mkDerivation {
    pname = "codex-bin";
    version = codexVersion;
    src = fetchurl {
      url = "https://registry.npmjs.org/@openai/codex/-/codex-${codexVersion}-${plat.npm}.tgz";
      inherit (plat) hash;
    };
    dontBuild = true;
    dontFixup = true;
    installPhase = ''
      mkdir -p $out/libexec $out/bin
      cp -r vendor/${plat.triple} $out/libexec/codex
      ln -s $out/libexec/codex/bin/codex $out/bin/codex
    '';
    meta.license = lib.licenses.asl20;
  };
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "pi-codex-bridge";
  version = "1.1.0";

  src = fetchurl {
    url = "https://registry.npmjs.org/@vanillagreen/pi-codex-bridge/-/pi-codex-bridge-${finalAttrs.version}.tgz";
    hash = "sha512-9kIGCmLg0gynAWiY38OTGrYwIlXM2c1fRNVEJ3FZfo+YONkXS/MBA9LmUz7E5yeOcz/xAuvuczzYjYqskg94Yg==";
  };

  dontBuild = true;

  installPhase = ''
    substituteInPlace bundle/index.js \
      --replace-fail 'options.executable ?? "codex"' 'options.executable ?? "${codex}/bin/codex"'
    mkdir -p $out
    cp -r . $out/
  '';

  passthru = { inherit codex; };

  meta = {
    description = "pi provider that runs Codex models through the Codex CLI app server";
    homepage = "https://github.com/vanillagreencom/kendex";
    license = lib.licenses.mit;
    platforms = builtins.attrNames codexPlatforms;
  };
})
