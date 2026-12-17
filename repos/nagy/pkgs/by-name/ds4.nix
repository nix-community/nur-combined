{
  lib,
  stdenv,
  fetchFromGitHub,
  nix-update-script,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "ds4";
  version = "0-unstable-2026-12-15";

  strictDeps = true;
  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "antirez";
    repo = "ds4";
    rev = "812770d85a35bcaa402cfd99bc2f35589131f011";
    hash = "sha256-zZYEsQF8ofbEcVUCfjeH9m6On28Ey71OfWXkvsU41Go=";
  };

  enableParallelBuilding = true;

  passthru.updateScript = nix-update-script { extraArgs = [ "--version=branch" ]; };

  # For a native build nixpkgs offers stdenv.adapters.impureUseNativeOptimizations.
  makeFlags = [ "cpu" ];

  doCheck = true;

  checkPhase = ''
    runHook preCheck
    make q4k-dot-test mxfp4-dot-test \
      tests/test_layer_pack tests/test_gpu_args tests/test_prompt_prefix
    ./tests/test_layer_pack
    ./tests/test_gpu_args
    ./tests/test_prompt_prefix
    ./ds4-eval --self-test-extractors
    runHook postCheck
  '';

  installPhase = ''
    runHook preInstall
    install -Dm755 -t $out/bin ds4 ds4-server ds4-bench ds4-eval ds4-agent
    runHook postInstall
  '';

  meta = {
    description = "Native inference engine for DeepSeek V4 Flash, GLM 5.2, and DeepSeek V4 PRO";
    homepage = "https://github.com/antirez/ds4";
    license = lib.licenses.mit;
    mainProgram = "ds4";
    platforms = lib.platforms.linux;
    maintainers = with lib.maintainers; [ nagy ];
  };
})
