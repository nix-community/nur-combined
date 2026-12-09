{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  sqlite,
  wrapGAppsHook4,
  openssl,
  gtk4,
  glib,
  webkitgtk_6_0,
  libadwaita,
  writeShellApplication,
  nix-update-script,
}:

rustPlatform.buildRustPackage rec {
  pname = "penguin-mail";
  version = "1.1.1";

  src = fetchFromGitHub {
    owner = "c9dev";
    repo = "penguin-mail";
    rev = "v${version}";
    hash = "sha256-xfAN3LirlgNOMQpjWXsjrbGcCSd4P0MUfQvzFwNdAEQ=";
  };

  cargoHash = "sha256-qhlLQCMduOesOw2iHskQppI63VUB8AHXzlXgdtVn0Nw=";

  nativeBuildInputs = [
    pkg-config
    wrapGAppsHook4
  ];

  buildInputs = [
    openssl
    sqlite
    gtk4
    glib
    webkitgtk_6_0
    libadwaita
  ];

  doCheck = false;

  preBuild = ''
    export AWS_LC_SYS_USE_SYSTEM=0
  '';

  passthru.updateScript = writeShellApplication {
    name = "update-penguin-mail";
    text = ''
      export UPDATE_NIX_ATTR_PATH="penguin-mail"
      exec ${lib.escapeShellArgs (nix-update-script { })} "$@"
    '';
  };

  meta = with lib; {
    description = "Penguin Mail";
    homepage = "https://github.com/c9dev/penguin-mail";
    license = licenses.gpl3Only; # Need to verify exact license
    maintainers = [ ];
    mainProgram = "penguin-mail";
  };
}
