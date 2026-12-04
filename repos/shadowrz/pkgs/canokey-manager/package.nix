{
  lib,
  stdenv,
  rustPlatform,
  fetchFromGitHub,
  installShellFiles,
  pkg-config,
  pcsclite,
  libusb1,
  nix-update-script,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "canokey-manager";
  version = "0.2.3";

  strictDeps = true;
  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "canokeys";
    repo = "canokey-manager";
    tag = "v${finalAttrs.version}";
    hash = "sha256-oB5QiGxSHdwWbeK9aqdVCOJwnK0zBsEqBL7ezna0ThI=";
  };

  cargoHash = "sha256-Yb/Zikcjqf6GvV7OGw1IEfmZy8x3vzO2fGBbyaAilbs=";

  nativeBuildInputs = [
    installShellFiles
    pkg-config
  ];

  buildInputs = [
    pcsclite
    libusb1
  ];

  postInstall = ''
    rm "$out/bin/ckman-mangen"
    installManPage man/*
  ''
  + lib.optionalString (stdenv.buildPlatform.canExecute stdenv.hostPlatform) ''
    for shell in bash fish zsh; do
      installShellCompletion --cmd ckman --"$shell" <("$out/bin/ckman" completions "$shell")
    done
  '';

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Command-line manager for CanoKey security keys";
    homepage = "https://github.com/canokeys/canokey-manager";
    license = with lib.licenses; [
      asl20
    ];
    maintainers = with lib.maintainers; [ shadowrz ];
    mainProgram = "ckman";
  };
})
