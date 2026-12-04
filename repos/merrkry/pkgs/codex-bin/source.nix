{ fetchurl }:

rec {
  version = "0.174.0";
  src = fetchurl {
    url = "https://github.com/openai/codex/releases/download/rust-v${version}/codex-package-x86_64-unknown-linux-musl.tar.zst";
    hash = "sha256-IWLTEWGyHKN+qFUjUxtAyFe27IqFGWqmF15Rd+9ndxA=";
  };
}
