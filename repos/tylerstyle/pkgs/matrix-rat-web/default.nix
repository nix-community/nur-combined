# matrix-rat's browser app as static files for a web server, taken from the Forgejo release
# (built there by .forgejo/workflows/release.yml with PUBLIC_URL=/matrix-rat/app/), pinned
# by hash. Nothing is compiled. The files are checked against the SHA256SUMS the release
# built them with, and nothing touches them afterwards (no fixup), so they stay as checked.
# Served at /matrix-rat/app/ from "${pkg}/share/matrix-rat-web". A server should send no ETag
# and no Last-Modified for it: every file in the Nix store has the mtime 1970, so validators
# made from mtime and size could stay the same across releases.
{
  lib,
  stdenvNoCC,
  fetchurl,
}:

stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "matrix-rat-web";
  version = "1.5.0";

  src = fetchurl {
    url = "https://git.tergelius.de/tylerstyle/matrix-rat/releases/download/v${finalAttrs.version}/matrix-rat-web-${finalAttrs.version}.tar.gz";
    hash = "sha256-5EZLHVIx/1fzrfDC4NNPn/3ttKoQFFHL8MqRIBlJ2VQ=";
  };

  dontConfigure = true;
  dontBuild = true;
  dontFixup = true;

  installPhase = ''
    runHook preInstall
    # Only regular files and folders, and exactly the files SHA256SUMS lists, as built.
    if [ -n "$(find . ! -type f ! -type d -print -quit)" ]; then
      echo "matrix-rat-web: the archive holds something that is no plain file" >&2
      exit 1
    fi
    diff -u <(find . -type f ! -path ./SHA256SUMS | sed 's|^\./||' | LC_ALL=C sort) \
            <(sed 's/^[0-9a-f]\{64\}  //' SHA256SUMS | LC_ALL=C sort)
    sha256sum --check --strict --quiet SHA256SUMS
    mkdir -p "$out/share/matrix-rat-web"
    cp -r . "$out/share/matrix-rat-web/"
    (cd "$out/share/matrix-rat-web" && sha256sum --check --strict --quiet SHA256SUMS)
    runHook postInstall
  '';

  meta = {
    description = "matrix-rat's browser app: static files for a web server, served under /matrix-rat/app/";
    homepage = "https://tergelius.de/matrix-rat/";
    changelog = "https://git.tergelius.de/tylerstyle/matrix-rat/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.asl20;
    # The release archive holds the browser build as made by matrix-rat's release workflow (wasm + JS).
    sourceProvenance = [ lib.sourceTypes.binaryBytecode ];
    platforms = lib.platforms.all;
  };
})
