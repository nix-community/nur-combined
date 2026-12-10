{
  lib,
  rustPlatform,
  pkg-config,
  aws-lc,
  fetchFromGitHub,
}:
rustPlatform.buildRustPackage rec {
  pname = "neocities-deploy";
  version = "0.1.31";
  src = fetchFromGitHub {
    owner = "kugland";
    repo = "neocities-deploy";
    tag = "v${version}";
    hash = "sha256-pKBp4qQIuYi+XzUqHaQV5K+DNTHvUJ6D33I2gBPw3d8=";
  };
  cargoHash = "sha256-o/2WHIU2h2h9tiglBWEDTn6xR+bPcK7SgNCLHXkKwvU=";
  # ureq's rustls uses aws-lc-rs; nixpkgs builds aws-lc-sys against a system
  # AWS-LC, which its build script finds through pkg-config.
  nativeBuildInputs = [ pkg-config ];
  buildInputs = [ aws-lc ];
  # mockito binds 127.0.0.1; the Darwin sandbox blocks loopback by default.
  __darwinAllowLocalNetworking = true;
  meta = with lib; {
    description = "A command-line tool for deploying your Neocities site";
    homepage = "https://github.com/kugland/neocities-deploy";
    license = licenses.gpl3;
    maintainers = [ maintainers.kugland ];
    mainProgram = "neocities-deploy";
  };
}
