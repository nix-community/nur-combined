{ fetchurl }:

rec {
  version = "0.177.3";
  src = fetchurl {
    url = "https://github.com/openai/codex/releases/download/rust-v${version}/codex-package-x86_64-unknown-linux-musl.tar.zst";
    hash = "sha256-V04RYmdjA+jfJGqKengXiKK7/oeNgyMzR4pSr3x3X9o=";
  };
}
