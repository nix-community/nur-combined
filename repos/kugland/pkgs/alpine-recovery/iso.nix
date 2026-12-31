# Alpine deletes superseded packages from its mirrors but keeps release ISOs,
# so the ISO is the only stable source. apks.nix downloads parts of it.
rec {
  version = "3.25.1";
  branch = "3.25";
  url = "https://dl-cdn.alpinelinux.org/alpine/v${branch}/releases/x86_64/alpine-extended-${version}-x86_64.iso";
}
