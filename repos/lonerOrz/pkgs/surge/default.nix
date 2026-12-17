{
  lib,
  buildGoModule,
  fetchFromGitHub,
}:

buildGoModule (finalAttrs: {
  pname = "surge";
  version = "0.13.1";

  # https://github.com/surge-downloader/surge
  src = fetchFromGitHub {
    owner = "SurgeDM";
    repo = "surge";
    tag = "v${finalAttrs.version}";
    hash = "sha256-L1df3p7Yfqa0yqOXEY2i8Ly/86TccfppkRpw4IwkZKc=";
  };

  vendorHash = "sha256-erB1eTWkTCbWiMBn6yAeEiLMqaeKyJKfw49sa932y8U=";

  # The releases feed mixes app tags (vX.Y.Z) with extension tags
  # (ext-vX.Y.Z); only match the app tags so nix-update doesn't try to
  # prefetch a nonexistent "vext-X.Y.Z" tarball.
  passthru.updateArgs = [ "--version-regex=^v([0-9].*)" ];

  ldflags = [
    "-s"
    "-w"
    "-X main.Version=${finalAttrs.version}"
  ];

  # Disable tests that try to create directories in user config paths
  doCheck = false;

  meta = {
    description = "Surge is an open-source download manager";
    homepage = "https://github.com/surge-downloader/surge";
    mainProgram = "surge";
    binaryNativeCode = true;
    license = lib.licenses.mit;
    platforms = lib.platforms.linux;
    maintainers = with lib.maintainers; [ lonerOrz ];
  };
})
