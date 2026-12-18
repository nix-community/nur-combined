{ fetchurl }:

rec {
  version = "0.179.0";
  src = fetchurl {
    url = "https://github.com/openai/codex/releases/download/rust-v${version}/codex-package-x86_64-unknown-linux-musl.tar.zst";
    hash = "sha256-2vAqw0F3XH8IBI03Dqf2XXyfrqxPa4iCelz1vVen4ck=";
  };
}
