{
  # keep-sorted start
  buildGoModule,
  callPackage,
  fetchFromGitHub,
  lib,
  makeWrapper,
  # keep-sorted end
}: let
  inherit (lib) getExe;

  # Sibling package directories resolve to scopes, so call the package directly.
  camoucat = callPackage ../camoucat {};
in
  buildGoModule (finalAttrs: {
    pname = "goandbypasscloudflare";
    version = "3.0.11";

    src = fetchFromGitHub {
      owner = "athuld";
      repo = "GoAndBypassCloudflare";
      tag = "v${finalAttrs.version}";
      hash = "sha256-iUbLxuUFX8yb+6l29m5LIkYQdyePShCSIOU9hsdiZ7o=";
    };

    vendorHash = "sha256-jr1Dfnb+9DDuf2eGEAKK53jE5iaxi1N7tKRcutYJJHw=";

    # go.mod asks for a newer Go patch release than nixpkgs ships.
    # uptrail: github:NixOS/nixpkgs#599489
    postPatch = ''
      sed -i -E 's/^go 1\.27\.[0-9]+$/go 1.27/' go.mod
    '';

    subPackages = ["cmd/goandbypasscloudflare"];

    nativeBuildInputs = [makeWrapper];

    # Match upstream's release build: static, stripped, no debug info.
    env.CGO_ENABLED = 0;
    ldflags = [
      "-s"
      "-w"
    ];

    # Root package tests resolve public hostnames, which the sandbox cannot.
    checkFlags = ["-short"];

    postInstall = ''
      wrapProgram $out/bin/goandbypasscloudflare \
        --set-default CAMOUFOX_BINARY_PATH ${getExe camoucat}
    '';

    meta = with lib; {
      # keep-sorted start
      description = "FlareSolverr-compatible Cloudflare challenge solver using a Camoufox browser pool";
      homepage = "https://github.com/athuld/GoAndBypassCloudflare";
      license = licenses.mit;
      mainProgram = "goandbypasscloudflare";
      platforms = platforms.linux;
      # keep-sorted end
    };
  })
