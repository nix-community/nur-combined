# Every package on the Extended ISO, except firmware that is not used.
#
# This is a fixed-output derivation, so its path depends only on the hash. A
# nixpkgs update rebuilds the image from it without downloading the ISO again,
# and choosing other packages for the image does not change the hash.
{
  runCommand,
  libarchive,
  iso,
}:
runCommand "alpine-recovery-apks-${iso.version}"
  {
    nativeBuildInputs = [ libarchive ];
    outputHashMode = "recursive";
    outputHash = "sha256-72D6/jhJAdE5VD3SCOWaap0jMtPX7WAcsoh07sqW2N0=";
    passthru = {
      inherit iso;
      inherit (iso) version branch;
    };
  }
  ''
    mkdir iso
    bsdtar -xf ${iso} -C iso --exclude '*/linux-firmware-*' apks/x86_64
    chmod -R u+w iso
    bsdtar -xf ${iso} -C iso 'apks/x86_64/linux-firmware-rtl_nic-*'

    mkdir -p $out/x86_64
    cp iso/apks/x86_64/{APKINDEX.tar.gz,*.apk} $out/x86_64/
    chmod 644 $out/x86_64/*
  ''
