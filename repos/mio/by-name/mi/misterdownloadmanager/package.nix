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
  nix-update-script,
  writeShellApplication,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "misterdownloadmanager";
  version = "0.5.2";

  src = fetchFromGitHub {
    owner = "anefzaoui";
    repo = "misterdownloadmanager";
    rev = "v${finalAttrs.version}";
    hash = "sha256-WRBG1npj6+//0YjWooMmw03ngVRkDx1WyhvwOL2+7sc=";
  };

  cargoLock = {
    lockFile = "${finalAttrs.src}/Cargo.lock";
    outputHashes = {
      "craft-atomic-0.1.0" = "sha256-6Q6qpUD73D9aUntjL9g9ovJHXwsWzQZpxsvlGsxEZmI=";
      "ecolor-0.37.0" = "sha256-DJMKiXh4+gb9iWz7gzLzqvc2wphKlzGyftS/JeC/sW8=";
      "librqbit-9.1.0" = "sha256-HG8QU12drTXWYCrTFhd/XbJLhpXR7Z7jf5wDzqzsH4k=";
      "winit-0.30.13" = "sha256-+67bk7cqhM5VHqROL3PeghmhKJvlPIxhU73ay45vaxw=";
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

  meta = {
    description = "Desktop download manager";
    homepage = "https://github.com/anefzaoui/misterdownloadmanager";
    license = lib.licenses.gpl3Plus;
    mainProgram = "misterdownloadmanager";
    platforms = lib.platforms.darwin;
  };
})
