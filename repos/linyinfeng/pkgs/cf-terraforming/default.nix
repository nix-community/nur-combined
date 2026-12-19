{
  buildGoModule,
  fetchFromGitHub,
  go_latest,
  lib,
  nix-update-script,
}:

# nixpkgs' default go lags behind upstream's go.mod, so build with the newest
# one available.
(buildGoModule.override { go = go_latest; }) rec {
  pname = "cf-terraforming";
  version = "0.31.0";
  src = fetchFromGitHub {
    owner = "cloudflare";
    repo = "cf-terraforming";
    rev = "v${version}";
    sha256 = "sha256-h+UdwHnfDoDitK8yqV0PpC1+0S93QxbOgMxQmsEXfME=";
  };

  vendorHash = "sha256-ddknRKskM1+zOfOTHKjsTmE3uQL2oqfDBrZEFFk+HmI=";

  ldflags = [
    "-s"
    "-w"
    "-X github.com/cloudflare/cf-terraforming/internal/app/cf-terraforming/cmd.versionString=${version}"
  ];

  doCheck = false;

  passthru = {
    # TODO: remove version guard once go_latest >= 1.27.5 reaches nixos-unstable
    # (and bump meta.broken to 1.27.5 once cf-terraforming updates to >= 0.32.0).
    updateScriptEnabled = lib.versionAtLeast go_latest.version "1.27.5";
    updateScript = nix-update-script { attrPath = pname; };
  };

  meta = with lib; {
    description = "A command line utility to facilitate terraforming your existing Cloudflare resources";
    homepage = "https://github.com/cloudflare/cf-terraforming";
    license = licenses.mpl20;
    broken = !(versionAtLeast go_latest.version "1.27.3");
    maintainers = with maintainers; [ yinfeng ];
  };
}
