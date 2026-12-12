{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  cmake,
  shader-slang,
  libclang,
  glibc,
  alsa-lib,
  autoPatchelfHook,
  nix-update-script,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "uzu";
  version = "0.7.14";

  src = fetchFromGitHub {
    owner = "trymirai";
    repo = "uzu";
    tag = finalAttrs.version;
    hash = "sha256-nUszOjp0Bvodvqk2NzTzwLTwOKPgnQBkHaNKVe8ZiPk=";
  };

  cargoLock = {
    lockFile = "${finalAttrs.src}/Cargo.lock";
    outputHashes = {
      "naga-30.0.1" = "sha256-MIXPaeILV901hB5835Bcb8HP+AFaXdINlZzK56ysusI=";
      "shader-slang-0.1.0" = "sha256-3gI5Wy2VcIHxIDUXZYTqDfEtuNs0zGy8fuD6RDCrOeI=";
      "shader-slang-sys-0.1.0" = "sha256-3gI5Wy2VcIHxIDUXZYTqDfEtuNs0zGy8fuD6RDCrOeI=";
    };
  };

  cargoBuildFlags = [
    "-p"
    "cli"
  ];

  nativeBuildInputs = [
    pkg-config
    cmake
    autoPatchelfHook
  ];

  buildInputs = [
    libclang
    shader-slang
    alsa-lib
  ];

  preBuild = ''
    unset AWS_LC_SYS_USE_SYSTEM
  '';

  env = {
    BINDGEN_EXTRA_CLANG_ARGS = "-isystem ${glibc.dev}/include";
    LIBCLANG_PATH = "${libclang.lib}/lib";
    SLANG_INCLUDE_DIR = "${lib.getDev shader-slang}/include";
    SLANG_LIB_DIR = "${lib.getLib shader-slang}/lib";
  };

  doCheck = false;

  postInstall = ''
    mv "$out/bin/cli" "$out/bin/uzu"
  '';

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "High-performance inference engine for AI models";
    homepage = "https://github.com/trymirai/uzu";
    license = lib.licenses.mit;
    mainProgram = "uzu";
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
  };
})
