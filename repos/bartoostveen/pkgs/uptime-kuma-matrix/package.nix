{
  lib,
  buildGoModule,
  fetchgit,
  nix-update-script,
}:

buildGoModule (finalAttrs: {
  pname = "uptime-kuma-matrix";
  version = "0.1.1";

  __structuredAttrs = true;
  strictDeps = true;

  src = fetchgit {
    url = "https://forge.koenoostveen.nl/koen/uptimekuma-matrix.git";
    tag = "v${finalAttrs.version}";
    hash = "sha256-dZlyfSDIgijILmXJIjwtV1MhzUsvI7wRLdEFy6xcDS0=";
  };

  vendorHash = "sha256-2FAqa7FNtFo7z3EqFKMESFLUx84b+KEy0VlUe1b2SBA=";

  ldflags = [ "-s" ];

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Very simple UptimeKuma webhook receiver for Matrix written in Go";
    homepage = "https://forge.koenoostveen.nl/koen/uptimekuma-matrix.git";
    license = [ ];
    maintainers = with lib.maintainers; [ bartoostveen ];
    mainProgram = "uptimekuma-matrix";
    platforms = lib.platforms.all;
  };
})
