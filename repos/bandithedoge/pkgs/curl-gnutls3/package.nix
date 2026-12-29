{
  curlWithGnuTls,
  fetchpatch,
}:
curlWithGnuTls.overrideAttrs (old: {
  patches = (old.patches or [ ]) ++ [
    (fetchpatch {
      url = "https://aur.archlinux.org/cgit/aur.git/plain/03_keep_symbols_compat.patch?h=libcurl3-gnutls";
      hash = "sha256-MNknbt/UqKc8zXNzMYDh+i/S/sphuG0jyL2jS4S2gQE=";
    })
  ];
})
