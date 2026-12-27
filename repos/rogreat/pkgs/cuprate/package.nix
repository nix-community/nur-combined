{
  lib,
  fetchFromGitHub,
  cmake,
  monero-cli,
  openssl,
  pkg-config,
  rustPlatform,
  sqlite,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "cuprate";
  version = "0.0.9";

  src = fetchFromGitHub {
    owner = "Cuprate";
    repo = "cuprate";
    tag = "cuprated-${finalAttrs.version}";
    hash = "sha256-j7swVsxOk52tRrxEBMJLPJgt/btWBXY+xJ5LSYxDHgY=";
    leaveDotGit = true;
    postFetch = ''
      cd $out
      git rev-parse HEAD > COMMIT
      rm -rf .git
    '';
  };

  postPatch = ''
    export GITHUB_SHA="$(cat COMMIT)"
  '';

  nativeBuildInputs = [
    cmake
    pkg-config
  ];

  buildInputs = [
    openssl
    sqlite
  ];

  cargoHash = "sha256-NDZb/DLNP35EKqsoLz/AallYyeHcm9M+DtNxZzq+PFQ=";

  # https://nixos.org/manual/nixpkgs/stable/#using-community-maintained-rust-toolchains
  env.RUSTC_BOOTSTRAP = 1;

  checkFlags = [
    "--skip=rpc::client::tests::localhost" # Failed
  ];

  preCheck = ''
    ln -s ${monero-cli}/bin/monerod monerod
  '';

  meta = {
    description = "Modular Monero node written in Rust";
    homepage = "https://cuprate.org";
    license = lib.licenses.agpl3Plus;
    maintainers = with lib.maintainers; [ RoGreat ];
    platforms = lib.platforms.linux;
    mainProgram = "cuprated";
  };
})
