{ lib, rustPlatform, fetchFromGitHub, installShellFiles }:

rustPlatform.buildRustPackage rec {
  pname = "tymaat";
  version = "0.3.0"; # without "v"

  src = fetchFromGitHub {
    owner = "x71c9";
    repo = "tymaat";
    rev = "v${version}";
    hash = "sha256-LOBaOfEJC/I9bnQgQ13oTETZBliI0UzlW8oOpDEdzkM=";
  };

  cargoLock.lockFile = ./Cargo.lock;

  nativeBuildInputs = [ installShellFiles ];

  doCheck = false;

  postInstall = ''
    installShellCompletion --cmd tymaat \
      --bash <($out/bin/tymaat completion bash) \
      --zsh <($out/bin/tymaat completion zsh) \
      --fish <($out/bin/tymaat completion fish)
    installShellCompletion --cmd tym \
      --bash <($out/bin/tymaat completion bash) \
      --zsh <($out/bin/tymaat completion zsh) \
      --fish <($out/bin/tymaat completion fish)
    ln -s $out/bin/tymaat $out/bin/tym
  '';

  mainProgram = "tymaat";

  meta = with lib; {
    description = "Develops software with an AI agent from a human-written, sectioned specification";
    homepage = "https://github.com/x71c9/tymaat";
    license = licenses.mit;
    maintainers = [];
    platforms = platforms.linux ++ platforms.darwin;
  };
}
