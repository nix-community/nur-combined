{
  lib,
  rustPlatform,
  fetchFromGitHub,
  nix-update-script,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "rust-anything";
  version = "6.0.0";

  __structuredAttrs = true;
  strictDeps = true;

  src = fetchFromGitHub {
    owner = "erkamyaman";
    repo = "rust-anything";
    tag = "v${finalAttrs.version}";
    hash = "sha256-8RC/JmOG0Fk9hpf1OF68hjAUBbv1wro4xsjRMx2eZT8=";
  };

  cargoHash = "sha256-HVsC/bFrRkkVKWUl9RIOo66qs0rgvtBwsyHQ2klz060=";

  # The crate's own test suite spawns `/bin/echo` and exercises host-process
  # behavior that the Nix build sandbox restricts, so it cannot run during
  # the package build.
  doCheck = false;

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "MCP server for rewriting app to Rust";
    longDescription = "MCP server to rewrite app to Rust, one piece at a time, checked against the original's recorded behavior at every step. TypeScript/JavaScript, Python, C, Go, Ruby and Java";
    homepage = "https://github.com/erkamyaman/rust-anything";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ johnrtitor ];
    mainProgram = "rust-anything";

  };
})
