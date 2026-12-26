{ lib, rustPlatform, fetchFromGitHub, installShellFiles }:

rustPlatform.buildRustPackage rec {
  pname = "tymaat";
  version = "0.2.0"; # without "v"

  src = fetchFromGitHub {
    owner = "x71c9";
    repo = "tymaat";
    rev = "v${version}";
    hash = "sha256-n9yzgMOwd9fxjla8d7wkHvBcKhIEnTL7hZtZwG9fCNg=";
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
    description = "Develops software with an AI agent from a hand-written, sectioned specification";
    homepage = "https://github.com/x71c9/tymaat";
    license = licenses.mit;
    maintainers = [];
    platforms = platforms.linux ++ platforms.darwin;
  };
}
