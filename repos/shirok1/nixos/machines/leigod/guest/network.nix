{
  lib,
  replaceVars,
  replaceVarsWith,
  busybox,
  nftables,
  iproute2,
  conntrack-tools,
  address,
  upstream,
}:

replaceVarsWith {
  name = "leigod-network";
  src = ./network.sh;
  dir = "bin";
  isExecutable = true;
  buildInputs = [ busybox ];
  replacements = {
    inherit address;
    path = lib.makeBinPath [
      nftables
      iproute2
      conntrack-tools
    ];
    rules = replaceVars ./dns-fallback.nft { inherit address upstream; };
  };
}
