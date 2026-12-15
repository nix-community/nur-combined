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
  version = "1.19.0-unstable-2026-12-15";
  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "Mic92";
    repo = "niks3";
    rev = "835171afe6a5ca5ecfce775925148a81528b9e83";
    hash = "sha256-QCCJMSojPBPQbT6RdS9X+o12KvQ429SFLjUj1D3/hls=";
  };

  vendorHash = "sha256-ll4RIGCv8xc6QHAM96Q97dkjKuvqTvN61ZZvM/9ZL8U=";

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
