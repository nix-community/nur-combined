{
  lib,
  rustPlatform,
  fetchFromGitHub,
  versionCheckHook,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "oxidot";
  version = "0.1.0";

  src = fetchFromGitHub {
    owner = "balx";
    repo = "oxidot";
    tag = "v${finalAttrs.version}";
    hash = "sha256-WLWMjRsTllg2M2PQqnJdApRQybbfE/J1dw2A0EXSq7M=";
  };

  cargoHash = "sha256-qVT+3OF9O/SuOqJw+IIWovSKd6T/9l4ZXTRHLSb6rk0=";

  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = true;

  meta = {
    description = "Fast, dependency-free Graphviz dot layout engine and SVG renderer";
    longDescription = ''
      Reimplements the `dot` layout engine, the DOT parser and an SVG writer in
      Rust with zero dependencies: network-simplex ranking, crossing
      minimization, spline routing, HTML-like labels and record shapes.
      Output follows dot's SVG structure, so post-processing tools keep working.
      Supports `-Tsvg`, `-Tjson` and `-Tplain`, and builds for WebAssembly.
    '';
    homepage = "https://github.com/balx/oxidot";
    changelog = "https://github.com/balx/oxidot/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ nagy ];
    mainProgram = "oxidot";
  };
})
