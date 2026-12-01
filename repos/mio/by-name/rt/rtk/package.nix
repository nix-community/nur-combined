{
  lib,
  fetchFromGitHub,
  rustPlatform,
  sqlite,
  git,
  nix-update,
  writeShellApplication,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "rtk";
  version = "1.3.0";

  src = fetchFromGitHub {
    owner = "rtk-ai";
    repo = "rtk";
    rev = "v${finalAttrs.version}";
    hash = "sha256-xLHs8+kw9hSGbenKBryCSpkLsYB5LseqBpLV/XCyAd0=";
  };

  cargoHash = "sha256-rom7Axo1S0J8mqddO3K5qZdzlyBFKTVmkzXeZzLA1qU=";

  # rusqlite links sqlite3 by name on darwin.
  buildInputs = [ sqlite ];

  # Tests spawn the freshly built CLI and touch the user's tool configuration.
  doCheck = false;

  passthru.updateScript = writeShellApplication {
    name = "update-rtk";
    runtimeInputs = [
      git
      nix-update
    ];
    text = ''
      version=$(git ls-remote --tags --refs https://github.com/rtk-ai/rtk.git \
        'refs/tags/v[0-9]*' | awk -F/ '{print $3}' | \
        grep -E '^v[0-9]+(\.[0-9]+){2}$' | sort -V | tail -n1)
      if [[ -z "$version" ]]; then
        echo "No matching stable rtk release tag found" >&2
        exit 1
      fi
      nix-update --version "''${version#v}" rtk
    '';
  };

  meta = {
    description = "Rust Token Killer — CLI proxy that minimizes LLM token consumption";
    homepage = "https://github.com/rtk-ai/rtk";
    changelog = "https://github.com/rtk-ai/rtk/blob/v${finalAttrs.version}/CHANGELOG.md";
    # The CLI is Apache-2.0 but links rtk-engine, which is BUSL-1.1.
    license = with lib.licenses; [
      asl20
      bsl11
    ];
    mainProgram = "rtk";
    platforms = lib.platforms.unix;
  };
})
