{ fetchurl }:

rec {
  version = "0.180.0";
  src = fetchurl {
    url = "https://github.com/openai/codex/releases/download/rust-v${version}/codex-package-x86_64-unknown-linux-musl.tar.zst";
    hash = "sha256-3Ml6vAo29XfJcF+ZBuP9+wQVYTidrPHh7Rjj8J8BKKE=";
  };
}
