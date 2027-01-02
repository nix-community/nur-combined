# The packages on Alpine's Extended ISO, without the firmware that is not used.
# Alpine deletes old packages from its mirrors, but keeps the ISOs.
{ fetchurl, libarchive }:
let
  version = "3.25.1";
  branch = "3.25";
in
fetchurl {
  name = "alpine-recovery-apks-${version}";
  url = "https://dl-cdn.alpinelinux.org/alpine/v${branch}/releases/x86_64/alpine-extended-${version}-x86_64.iso";
  # Of the unpacked packages, so it is not the one that Alpine publishes.
  hash = "sha256-72D6/jhJAdE5VD3SCOWaap0jMtPX7WAcsoh07sqW2N0=";
  recursiveHash = true;
  downloadToTemp = true;
  nativeBuildInputs = [ libarchive ];
  postFetch = ''
    mkdir $out
    bsdtar -xf $downloadedFile -C $out --strip-components 1 --exclude '*/linux-firmware-*' apks/x86_64
    chmod u+w $out/x86_64
    bsdtar -xf $downloadedFile -C $out --strip-components 1 'apks/x86_64/linux-firmware-rtl_nic-*'
  '';
  passthru = { inherit version branch; };
}
