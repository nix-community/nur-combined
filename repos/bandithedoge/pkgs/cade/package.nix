{
  fetchFromGitHub,
  lib,
  nix-update-script,
  rustPlatform,

  pkg-config,
  sqlite,
}:
rustPlatform.buildRustPackage {
  pname = "cade";
  version = "0.1.3-unstable-2026-12-16";
  src = fetchFromGitHub {
    owner = "manic-systems";
    repo = "cade";
    rev = "caa3270be0f682d6a5518155c280e493a4e327af";
    hash = "sha256-UolrJLzJ4V/rM19fcsq6pra86emS5S+y7Ilh5AIGh6Q=";
  };

  cargoHash = "sha256-CJbWZN74kfQsAPjB4uwkHuAnodIt0O8q/78hjKD5toc=";

  nativeBuildInputs = [ pkg-config ];

  buildInputs = [ sqlite ];

  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--version"
      "branch"
    ];
  };

  meta = {
    description = "Intelligent, cascading environment manager";
    homepage = "https://github.com/manic-systems/cade";
    license = lib.licenses.eupl12;
    platforms = lib.platforms.unix;
    mainProgram = "cade";
    maintainers = [ lib.maintainers.bandithedoge ];
  };
}
