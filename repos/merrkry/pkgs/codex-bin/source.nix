{ fetchurl }:

rec {
  version = "0.173.0";
  src = fetchurl {
    url = "https://github.com/openai/codex/releases/download/rust-v${version}/codex-package-x86_64-unknown-linux-musl.tar.zst";
    hash = "sha256-09dSO2Ui/XQug5zrWFBiu4LhCN79pT9acyUWsBCSYic=";
  };
}
