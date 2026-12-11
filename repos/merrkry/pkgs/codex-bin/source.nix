{ fetchurl }:

rec {
  version = "0.177.1";
  src = fetchurl {
    url = "https://github.com/openai/codex/releases/download/rust-v${version}/codex-package-x86_64-unknown-linux-musl.tar.zst";
    hash = "sha256-HFeM2bcpZn0u/qQHisZHhgY+2SG7iS1GKtuKmasVdYc=";
  };
}
