{ fetchurl }:
let
  version = "3.25.1";
  branch = "3.25";
in
# Alpine deletes superseded packages from its mirrors but keeps release ISOs,
# so the ISO is the only stable source. The hash is published next to it.
(fetchurl {
  url = "https://dl-cdn.alpinelinux.org/alpine/v${branch}/releases/x86_64/alpine-extended-${version}-x86_64.iso";
  sha256 = "13aafcc944ad8d6a57c1ebc1b1c732f898cf7a32a093109e06c58b665d110a08";
})
// {
  inherit version branch;
}
