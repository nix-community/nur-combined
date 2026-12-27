{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  git,
  cmake,
  openssl,
  apple-sdk,
  zstd,
  libclang,
  nix-update-script,
  writeShellApplication,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "misterdownloadmanager";
  version = "0.6.1";

  src = fetchFromGitHub {
    owner = "anefzaoui";
    repo = "misterdownloadmanager";
    rev = "v${finalAttrs.version}";
    hash = "sha256-Gkg4uNnQ7q0V7jtV/kG6fTowvBcS9koZmLYXpM/1bWM=";
  };

  cargoLock = {
    lockFile = "${finalAttrs.src}/Cargo.lock";
    outputHashes = {
      "accesskit-0.25.2" = "sha256-4uyNCsloL3UJuRDDWg/JX3JaA7xkOmEEemowGxvLx7U=";
      "craft-atomic-0.1.0" = "sha256-5+3SXAbiqbl0iS0QR+Fv/Cmpz8/pcGfwZqXTTlHNgTE=";
      "ecolor-0.37.0" = "sha256-D+4k4DHOKB+JAhlHnloXskBpVxVVKVI7dEuBOKdJw/k=";
      "librqbit-9.1.0" = "sha256-KNMHNNUu/pnulEDVYXEE0WZtH22BLcEK3sw+JZo4Mxg=";
      "librqbit-utp-0.7.0" = "sha256-hIYHHQTanM5RpFI+xjQ9nnKLK1pliIf9cVUAQGM+VAU=";
      "naga-30.0.1" = "sha256-Xgrwfu4BxtDtOz0IpmMThX/Uiiq4cGiOciRrNpYKWGg=";
      "windows-link-0.2.1" = "sha256-vljURt8SiqTvfOJYMgr9zWSBfNAcmFLHP1YNmFYBti4=";
      "windows-link-0.101.0" = "sha256-lKLjHLjTFy971w1AEj6Md/BU3O9Ob8H3zmQASdk2qRg=";
      "winit-0.30.13" = "sha256-HLWnX1Ny+DpW/Np6Q7h4FU7vS1nWVzr5nle3JAsVnnQ=";
    };
    allowBuiltinFetchGit = true;
  };

  cargoBuildFlags = [
    "-p"
    "mdm-app"
  ];
  cargoInstallFlags = [
    "-p"
    "mdm-app"
  ];

  nativeBuildInputs = [
    pkg-config
    git
    cmake
    # BoringSSL (wreq's TLS) generates bindings through libclang.
    rustPlatform.bindgenHook
    libclang
  ];

  preBuild = "unset AWS_LC_SYS_USE_SYSTEM";
  doCheck = false;

  passthru.updateScript = writeShellApplication {
    name = "update-misterdownloadmanager";
    text = ''
      export UPDATE_NIX_ATTR_PATH="misterdownloadmanager"
      exec ${
        lib.escapeShellArgs (nix-update-script {
          extraArgs = [ "--use-github-releases" ];
        })
      } "$@"
    '';
  };

  buildInputs = [
    openssl
    apple-sdk
    zstd
  ];

  env = {
    LIBCLANG_PATH = "${libclang.lib}/lib";
  };

  meta = {
    description = "Desktop download manager";
    homepage = "https://github.com/anefzaoui/misterdownloadmanager";
    license = lib.licenses.gpl3Plus;
    mainProgram = "misterdownloadmanager";
    platforms = lib.platforms.darwin;
  };
})
