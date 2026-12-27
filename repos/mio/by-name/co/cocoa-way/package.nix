{
  lib,
  rustPlatform,
  fetchFromGitHub,
  makeWrapper,
  pkg-config,
  libxkbcommon,
  xkeyboard-config,
  nix-update-script,
  writeShellApplication,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "cocoa-way";
  version = "2.1.6";

  src = fetchFromGitHub {
    owner = "J-x-Z";
    repo = "cocoa-way";
    rev = "v${finalAttrs.version}";
    hash = "sha256-LODGyVqngjedtuKYLbJDyqJaMpeSnM0qCOrg6x2I48s=";
  };

  cargoHash = "sha256-keHFnysyTNpdEauA0ycbrpcBh/MSvqjfx26rOsWPQuA=";

  nativeBuildInputs = [
    makeWrapper
    pkg-config
  ];
  buildInputs = [ libxkbcommon ];

  # The native AppKit integration tests need an interactive macOS session.
  doCheck = false;

  postInstall = ''
    wrapProgram "$out/bin/cocoa-way" \
      --set XKB_CONFIG_ROOT "${xkeyboard-config}/share/X11/xkb"
  '';

  passthru.updateScript = writeShellApplication {
    name = "update-cocoa-way";
    text = ''
      export UPDATE_NIX_ATTR_PATH="cocoa-way"
      exec ${lib.escapeShellArgs (nix-update-script { })} "$@"
    '';
  };

  meta = {
    description = "Native macOS Wayland compositor and Linux application control plane";
    homepage = "https://github.com/J-x-Z/cocoa-way";
    license = lib.licenses.gpl3Only;
    platforms = lib.platforms.darwin;
    mainProgram = "cocoa-way";
  };
})
