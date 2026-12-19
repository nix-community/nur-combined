{
  lib,
  rustPlatform,
  pkg-config,
  aws-lc,
  fetchFromGitHub,
}:
rustPlatform.buildRustPackage rec {
  pname = "neocities-deploy";
  version = "0.2.0";
  src = fetchFromGitHub {
    owner = "kugland";
    repo = "neocities-deploy";
    tag = "v${version}";
    hash = "sha256-kGVaCr+n3F2tQX5nFISLPwa4BYsKjd8vrcugZN9TT9o=";
  };
  cargoHash = "sha256-tfWdhpmsNsOJJpPbOCTEzJ9toVpLZEeuO04wYEpdDsw=";
  # ureq's rustls uses aws-lc-rs; nixpkgs builds aws-lc-sys against a system
  # AWS-LC, which its build script finds through pkg-config.
  nativeBuildInputs = [ pkg-config ];
  buildInputs = [ aws-lc ];
  # mockito binds 127.0.0.1; the Darwin sandbox blocks loopback by default.
  __darwinAllowLocalNetworking = true;
  meta = with lib; {
    description = "A command-line tool for deploying your Neocities site";
    homepage = "https://github.com/kugland/neocities-deploy";
    license = licenses.gpl3Plus;
    maintainers = [ maintainers.kugland ];
    mainProgram = "neocities-deploy";
  };
}
