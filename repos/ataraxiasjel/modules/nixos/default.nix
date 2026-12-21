{
  authentik = ./authentik.nix;
  endfield = ./endfield.nix;
  flclashx = ./flclashx.nix;
  flibrary-opds = ./flibrary-opds.nix;
  homepage = ./homepage.nix;
  hoyolab = ./hoyolab.nix;
  lanotifica = ./lanotifica.nix;
  mcp-gateway = ./mcp-gateway.nix;
  memogram = ./memogram.nix;
  memos = ./memos.nix;
  opencodex = ./opencodex.nix;
  prometheus-exporters = import ./prometheus-exporters;
  rinetd = ./rinetd.nix;
  rustic = ./rustic.nix;
  suwayomi-server = ./suwayomi-server.nix;
  syncyomi = ./syncyomi.nix;
  telemt = ./telemt.nix;
  whoogle = ./whoogle.nix;
  wopiserver = ./wopiserver.nix;
}
