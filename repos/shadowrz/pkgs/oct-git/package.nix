{
  lib,
  rustPlatform,
  fetchFromGitea,
  pkg-config,
  aws-lc,
  dbus,
  sqlite,
  pcsclite,
  nix-update-script,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "oct-git";
  version = "0.1.12";

  strictDeps = true;
  __structuredAttrs = true;

  src = fetchFromGitea {
    domain = "codeberg.org";
    owner = "openpgp-card";
    repo = "oct-git";
    tag = "v${finalAttrs.version}";
    hash = "sha256-Dvgtk8FKTgSQpL3cx0BHnQnTkLXczUwHU+ZKl+7BOUQ=";
  };

  cargoHash = "sha256-Nuk8yROlOnvcn77e4T5C0LQStm7mJWsxwQ5dpJT1jMg=";

  nativeBuildInputs = [
    pkg-config
  ];

  buildInputs = [
    aws-lc
    dbus
    pcsclite
    sqlite
  ];

  env = {
    LIBSQLITE3_SYS_USE_PKG_CONFIG = true;
    AWS_LC_SYS_USE_SYSTEM = 1;
  };

  doCheck = false; # https://codeberg.org/openpgp-card/oct-git/issues/31

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "A simple tool for Git signing and verification with a focus on OpenPGP cards";
    homepage = "https://codeberg.org/openpgp-card/oct-git";
    license = with lib.licenses; [
      asl20
      mit
      cc-by-sa-40
      cc0
    ];
    maintainers = with lib.maintainers; [ shadowrz ];
    mainProgram = "oct-git";
  };
})
