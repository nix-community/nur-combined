{
  lib,
  rustPlatform,
  fetchCrate,
  pkg-config,
  zstd,
  aws-lc,
  sqlite,
}:
rustPlatform.buildRustPackage rec {
  pname = "pmat";
  version = "3.46.0";
  src = fetchCrate {
    inherit pname version;
    # The crate ships ROADMAP.yaml and roadmap.yaml, which collide on macOS
    # file systems and give a different hash there. The build reads neither.
    postFetch = ''
      rm -f $out/ROADMAP.yaml $out/roadmap.yaml
    '';
    hash = "sha256-uVmy13loPKaDxuJqhb5svuPmCS3R11tn9QCS20F1DRA=";
  };
  cargoHash = "sha256-UseNRjmSVk5+YwJXBacDS9oZDj4kOOfkcRiaIkkMcXc=";
  nativeBuildInputs = [pkg-config];
  buildInputs = [zstd aws-lc sqlite];
  # rustc 1.99.1 panics in ThinLTO on this crate ("index out of bounds" in
  # rustc_codegen_ssa/src/back/lto.rs).
  env.CARGO_PROFILE_RELEASE_LTO = "off";
  # Upstream tests need network access or a rustup toolchain.
  doCheck = false;
  meta = {
    description = "Code quality and AI context toolkit (CLI, MCP, HTTP)";
    homepage = "https://github.com/paiml/paiml-mcp-agent-toolkit";
    license = with lib.licenses; [mit asl20];
    maintainers = [lib.maintainers.akshatagarwl];
    mainProgram = "pmat";
  };
}
