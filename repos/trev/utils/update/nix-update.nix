# nix-update 1.17.0 fails to update multi-output packages with patches (duckdb),
# because its check for patches merged upstream only creates the out output
#
# shared by the update dev shell and packages.nix, so the store path that
# nix-update-script embeds in each updateScript is the one the shell provides
{
  nix-update,
  fetchpatch,
}:
nix-update.overrideAttrs (previousAttrs: {
  patches = previousAttrs.patches or [ ] ++ [
    # https://github.com/Mic92/nix-update/issues/706
    (fetchpatch {
      name = "revert-dropping-merged-patches.patch";
      url = "https://github.com/Mic92/nix-update/commit/5f8a839bcfd44abd265c2e06e7b9d2f5bec7722e.patch";
      hash = "sha256-6FHQFRU7VKB71IEdUNNh8Ev6+vsY/hB3hkn3nFGxsc8=";
    })
  ];
})
