{
  fetchFromGitHub,
  lib,
  pkgsCross,
  stdenvNoCC,
  tree-sitter,
  wabt,
}:

let
  inherit (pkgsCross.wasi32.stdenv) cc;
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "zed-blood";
  version = "0.0.22";

  src = fetchFromGitHub {
    owner = "anomalyco";
    repo = "blood";
    tag = "v${finalAttrs.version}";
    sparseCheckout = [ "editors/zed" ];
    hash = "sha256-iRxZrX0Zhd9E3IZKwXNANK7oUka3mDHVsW/2w2RimLM=";
  };
  sourceRoot = "${finalAttrs.src.name}/editors/zed";

  nativeBuildInputs = [ cc ];

  dontConfigure = true;

  # the flags zed compiles grammars with, except for the startup files: they import
  # __wasi_init_tp, which tree-sitter doesn't provide
  buildPhase = ''
    runHook preBuild

    grep -qF 'rev = "${finalAttrs.passthru.grammar.rev}"' extension.toml || {
      echo "extension.toml pins another grammar revision:" >&2
      grep -F 'rev = ' extension.toml >&2
      exit 1
    }

    mkdir grammars
    ${cc.targetPrefix}cc -fPIC -shared -Os -nostartfiles \
      -Wl,--no-entry -Wl,--export=tree_sitter_blood -Wl,--max-memory=4294967296 \
      -I ${finalAttrs.passthru.grammar}/src ${finalAttrs.passthru.grammar}/src/{parser,scanner}.c \
      -o grammars/blood.wasm

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    mkdir $out
    cp -r extension.toml grammars languages $out

    runHook postInstall
  '';

  doInstallCheck = true;
  nativeInstallCheckInputs = [ wabt ];
  installCheckPhase = ''
    runHook preInstallCheck

    # zed only logs an error when a grammar imports a function that tree-sitter doesn't provide
    wasm-objdump --details --section=Import $out/grammars/blood.wasm > imports
    grep -qF '<- env.memory' imports
    sed -n 's/^ - func.* <- [^.]*\.//p' imports | while read -r import; do
      grep -qF "\"$import\"" ${tree-sitter.src}/lib/src/wasm-stdlib/imports.txt || {
        echo "tree-sitter doesn't provide $import, which blood.wasm imports" >&2
        exit 1
      }
    done

    runHook postInstallCheck
  '';

  passthru = {
    # the revision in extension.toml, which update.sh keeps in sync
    grammar = fetchFromGitHub {
      owner = "anomalyco";
      repo = "tree-sitter-blood";
      rev = "53868306130cb4039580b2d12bf9d57684f93ab8";
      hash = "sha256-5QUow1++wPsIuoDDuCIO/WQfLENPzgGqlgAFRE8BxIc=";
    };

    updateScript = [
      "bash"
      "packages/zed-blood/update.sh"
    ];
  };

  meta = {
    description = "Blood language support for the Zed editor";
    homepage = "https://github.com/anomalyco/blood/tree/dev/editors/zed";
    changelog = "https://github.com/anomalyco/blood/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.mit;
    platforms = lib.platforms.all;
  };
})
