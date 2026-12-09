{ fetchurl }:

rec {
  version = "0.175.0";
  src = fetchurl {
    url = "https://github.com/openai/codex/releases/download/rust-v${version}/codex-package-x86_64-unknown-linux-musl.tar.zst";
    hash = "sha256-G+NMRDKckasL0p4hioA1JEvJdxLRrG5t1oWazzWsNJ0=";
  };
}
