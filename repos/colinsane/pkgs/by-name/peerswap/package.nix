# based on: <https://github.com/fort-nix/nix-bitcoin/pull/462>
{
  buildGoModule,
  fetchFromGitHub,
  lib,
  nix-update-script,
}:

buildGoModule (finalAttrs: {
  pname = "peerswap";
  version = "3.99";

  src = fetchFromGitHub {
    owner = "ElementsProject";
    repo = "peerswap";
    rev = "v${finalAttrs.version}";
    hash = "sha256-mVse+97Q3EzLCgBwK2dXSD/LTUFGUe5W8p900G7ZOiI=";
  };

  subPackages = [
    "cmd/peerswaplnd/peerswapd"
    "cmd/peerswaplnd/pscli"
    "cmd/peerswap-plugin" # this becomes the actual `peerswap` binary
  ];

  vendorHash = "sha256-42iyPebEAmBSWatXkopYqSuaQtwnn275tqRuw/6+mDM=";
  proxyVendor = true;

  postPatch = ''
    # upstream Makefile builds with `-ldflags "-X main.GitCommit=<hash>"`, but we bypass Makefile and have to do that manually.
    # GOFLAGS or CGO_LDFLAGS could both sort of do this, but they struggle with the spaces/quoting of the above,
    # so instead i manually patch in the values
    substituteInPlace cmd/peerswap-plugin/main.go \
      --replace-fail 'var GitCommit string' 'var GitCommit string = "${finalAttrs.src.rev}"'
    substituteInPlace cmd/peerswaplnd/peerswapd/main.go \
      --replace-fail 'var GitCommit string' 'var GitCommit string = "${finalAttrs.src.rev}"'
    substituteInPlace cmd/peerswaplnd/pscli/main.go \
      --replace-fail 'var GitCommit string' 'var GitCommit string = "${finalAttrs.src.rev}"'
  '';

  postInstall = ''
    # the upstream Makefile compiles peerswap-plugin/main.go into a binary named `peerswap`,
    # but since we use buildGoModule, that doesn't go through the Makefile and we have to manually rename.
    mv $out/bin/peerswap-plugin $out/bin/peerswap
  '';

  passthru = {
    updateScript = nix-update-script { };
  };

  meta = {
    description = "PeerSwap enables Lightning Network nodes to balance their channels by facilitating atomic swaps with direct peers.";
    homepage = "https://peerswap.dev";
    maintainers = with lib.maintainers; [ colinsane ];
    license = lib.licenses.mit;
    platforms = lib.platforms.linux;
  };
})
