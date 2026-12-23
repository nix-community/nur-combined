{
  lib,
  buildGoModule,
  fetchFromGitHub,
  nix-update-script,
}:

buildGoModule (finalAttrs: {
  pname = "dnspick";
  version = "2.4.0";

  src = fetchFromGitHub {
    owner = "palemoky";
    repo = "dnspick";
    tag = "v${finalAttrs.version}";
    hash = "sha256-srNMLZwhafuNAOLAO2gS4ZOLgQWt3P2DVJoOJ6H83So=";
  };

  vendorHash = "sha256-ydR0vpLCqHXs7K77Xj5A7JNOQkXtral5BedFXwyAPHo=";

  ldflags =
    let
      buildinfoPkg = "github.com/palemoky/dnspick/internal/buildinfo";
    in
    [
      "-s"
      "-w"
      "-X ${buildinfoPkg}.Version=v${finalAttrs.version}"
      "-X ${buildinfoPkg}.Commit=v${finalAttrs.version}"
      "-X ${buildinfoPkg}.Date=unknown"
    ];

  # Tests probe real DNS servers and need network access.
  doCheck = false;

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Cross-platform DNS benchmark CLI";
    homepage = "https://github.com/palemoky/dnspick";
    changelog = "https://github.com/palemoky/dnspick/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.mit;
    mainProgram = "dnspick";
    platforms = lib.platforms.unix;
  };
})
