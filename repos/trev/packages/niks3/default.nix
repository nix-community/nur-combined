{
  buildGoModule,
  fetchFromGitHub,
  lib,
  makeWrapper,
  nix,
  nix-update-script,
  # Socket niks3-hook uses when --socket isn't passed, matching upstream's niks3-hook package
  # so niks3's auto-upload NixOS module can override it; null keeps the built-in default
  postBuildHookSocketPath ? null,
}:

buildGoModule (finalAttrs: {
  pname = "niks3";
  version = "1.19.0-unstable-2026-12-08";
  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "Mic92";
    repo = "niks3";
    rev = "c3ca5367ce8110dad8f19ebdec0cab40f7cc6780";
    hash = "sha256-EJqRQ/PTkGPe6HxHh68k3xgD4mxhdVy0nw+tOmjXYx4=";
  };

  vendorHash = "sha256-8ODkmOGLj6fntg9b1qFotZir9lxTts21fn8Jr2OvELw=";

  subPackages = [
    "cmd/niks3"
    "cmd/niks3-hook"
    "cmd/niks3-server"
  ];

  nativeBuildInputs = [ makeWrapper ];

  ldflags = [
    "-s"
  ]
  ++ lib.optionals (postBuildHookSocketPath != null) [
    "-X"
    "github.com/Mic92/niks3/hook.DefaultSocketPath=${postBuildHookSocketPath}"
  ];

  # niks3 shells out to `nix path-info`, whose output differs between Nix and Lix
  # https://github.com/Mic92/niks3/issues/181
  postInstall = ''
    wrapProgram $out/bin/niks3 --prefix PATH : ${lib.makeBinPath [ nix ]}
  '';

  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--commit"
      "--version=branch=main"
      "${finalAttrs.pname}-latest"
    ];
  };

  meta = {
    description = "S3-backed Nix binary cache with garbage collection";
    mainProgram = "niks3";
    homepage = "https://github.com/Mic92/niks3";
    changelog = "https://github.com/Mic92/niks3/commits/main";
    license = lib.licenses.mit;
    platforms = lib.platforms.unix;
  };
})
