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
  version = "1.19.0-unstable-2026-12-25";
  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "Mic92";
    repo = "niks3";
    rev = "975e9bda124df6927c24225e9c3fa4fac7b81b3d";
    hash = "sha256-Mc45cgrCh6LmHchvucHy3m6+xtv9nsKu10c0584CUY8=";
  };

  vendorHash = "sha256-GoYbrmRMpZCwc40PUG6rH9BD1Js0eDZTuh/1NPPAIdo=";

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
