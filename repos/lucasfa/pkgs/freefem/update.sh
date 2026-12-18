#!/usr/bin/env nix-shell
#!nix-shell -i bash -p coreutils curl gawk nix gnused

# Prints the Nix list for pkgs/freefem/3rdparty.nix.
# Usage: pkgs/freefem/update.sh v4.17 > pkgs/freefem/3rdparty.nix
# The tag must match `version` in pkgs/freefem/default.nix.

set -euo pipefail

VERSION="${1:?usage: $0 <FreeFem tag, e.g. v4.17>}"
SOURCE_URL="https://raw.githubusercontent.com/FreeFem/FreeFem-sources/$VERSION/3rdparty/getall"

# Upstream URLs that died. The replacements are checked against the MD5
# that getall records, so they are byte-identical to the originals.
declare -A REPLACEMENTS=(
    ["Ipopt-3.12.4.tgz"]="https://web.archive.org/web/2020id_/http://www.coin-or.org/download/source/Ipopt/Ipopt-3.12.4.tgz"
)

# getall entries the build never unpacks:
# - BLAS: default.nix gives FreeFem and PETSc the system BLAS/LAPACK.
# - libpthread-google: only Windows builds use it.
# - mshmet: its sources are vendored in 3rdparty/mshmet.
# - The rest: after ./reconfigure, FreeFem takes these libraries from the
#   PETSc it built (ARPACK comes from SLEPc's arpack-ng).
# To recheck after a bump, list what a build unpacks:
#   grep -oE 'pkg/[^ ;]+\.(tar\.gz|tgz|zip)' <build log> | sort -u
declare -A SKIP=(
    ["blas-3.7.1.tgz"]=1
    ["cblas.tgz"]=1
    ["OpenBLAS.tar.gz"]=1
    ["libpthread-google.tar.gz"]=1
    ["mshmet.2012.04.25.tgz"]=1
    ["arpack96.tar.gz"]=1
    ["patch.tar.gz"]=1
    ["metis-5.1.0.tar.gz"]=1
    ["ParMetis-4.0.3.tar.gz"]=1
    ["scalapack-2.1.0.tgz"]=1
    ["scotch-v6.1.0.tar.gz"]=1
    ["SuiteSparse-4.4.4.tar.gz"]=1
    ["superlu-5.2.2.zip"]=1
    ["tetgen1.5.1-beta1.tar.gz"]=1
    ["mmg.zip"]=1
    ["parmmg.zip"]=1
    ["htool.zip"]=1
    ["hpddm.zip"]=1
)

entry() {
    cat << EOF
  {
    name = "$1";
    url = "$2";
    sha256 = "$3";
  }
EOF
}

# Direct FreeFem deps, from 3rdparty/getall:
# download(title, url, mirror dir, file name, md5)
SOURCES=$(curl -sfL "$SOURCE_URL" |
          gawk '
            BEGIN { RS=";" }
            match($0, /download\(([^)]+)/, a) { gsub(/\n|\s|'\''/, "", a[1]); print a[1] }
          ' |
          grep -v '#')

echo "["

for SRC in $SOURCES ; do
    PKG=$(echo "$SRC" | cut -d, -f4)
    MD5=$(echo "$SRC" | cut -d, -f5)
    [ -n "${SKIP[$PKG]:-}" ] && continue
    URL=${REPLACEMENTS[$PKG]:-$(echo "$SRC" | cut -d, -f2)}
    OUT=$(timeout 120 nix-prefetch-url --print-path "$URL" 2>/dev/null || true)
    if [ -z "$OUT" ] ; then
        URL="https://pkgs.freefem.org/$PKG"
        OUT=$(timeout 120 nix-prefetch-url --print-path "$URL" 2>/dev/null || true)
    fi
    if [ -z "$OUT" ] ; then
        echo "error: cannot download $PKG; add a working URL to REPLACEMENTS" >&2
        exit 1
    fi
    SHA256=$(echo "$OUT" | head -1)
    GOT_MD5=$(md5sum < "$(echo "$OUT" | tail -1)" | cut -d' ' -f1)
    if [ -n "$MD5" ] && [ "$GOT_MD5" != "$MD5" ] ; then
        echo "error: $PKG from $URL has MD5 $GOT_MD5, getall expects $MD5" >&2
        exit 1
    fi
    entry "$PKG" "$URL" "$SHA256"
done

# PETSc and SLEPc deps. ff-petsc runs PETSc's configure with
# --with-packages-download-dir, and configure lists the tarballs it is
# missing, with mirrors, and stops ("Download the following packages").
# To refresh this list after a PETSc bump, build once and paste each
# package's URLs here, one line per package; the first one that downloads
# wins. PETSc finds the file by the URL's base name.
PETSC_DEPS=(
    "https://www.mpich.org/static/downloads/5.0.0/mpich-5.0.0.tar.gz https://web.cels.anl.gov/projects/petsc/download/externalpackages/mpich-5.0.0.tar.gz"
    "https://github.com/hypre-space/hypre/archive/85b779557005b2eb94c231c1b516e988b87f4e53.tar.gz"
    "https://gitlab.com/slepc/slepc/-/archive/v3.25.1/slepc-v3.25.1.tar.gz"
    "https://github.com/DrTimothyAldenDavis/SuiteSparse/archive/v7.12.2.tar.gz"
    "https://mirrors.kernel.org/gnu/bison/bison-3.8.2.tar.gz https://ftp.gnu.org/gnu/bison/bison-3.8.2.tar.gz"
    "https://bitbucket.org/petsc/pkg-metis/get/v5.1.0-p12.tar.gz"
    "https://bitbucket.org/petsc/pkg-parmetis/get/v4.0.3-p9.tar.gz"
    "https://gitlab.inria.fr/scotch/scotch/-/archive/v7.0.11/scotch-v7.0.11.tar.gz https://web.cels.anl.gov/projects/petsc/download/externalpackages/scotch-v7.0.11.tar.gz"
    "https://github.com/Reference-ScaLAPACK/scalapack/archive/v2.2.3.tar.gz"
    "https://mumps-solver.org/MUMPS_5.8.2.tar.gz https://web.cels.anl.gov/projects/petsc/download/externalpackages/MUMPS_5.8.2.tar.gz"
    "https://mirrors.kernel.org/gnu/gsl/gsl-2.8.tar.gz https://ftp.gnu.org/gnu/gsl/gsl-2.8.tar.gz"
    "https://github.com/hpddm/hpddm/archive/b79bf2a23284c4eca63ea04b5c18a325b664db1d.tar.gz"
    "https://github.com/htool-ddm/htool/archive/939f8a39b40d5c8b232c383cad4c04a6307ec6e5.tar.gz"
    "https://github.com/MmgTools/mmg/archive/v5.8.0.tar.gz"
    "https://github.com/MmgTools/ParMmg/archive/v1.5.0.tar.gz"
    "https://github.com/xiaoyeli/superlu/archive/b814567e6cdeba61edffe45839a4043a46215c7a.tar.gz"
    "http://www.tetgen.org/1.5/src/tetgen1.6.0.tar.gz https://web.cels.anl.gov/projects/petsc/download/externalpackages/tetgen1.6.0.tar.gz"
)

for CANDIDATES in "${PETSC_DEPS[@]}" ; do
    SHA256=
    for URL in $CANDIDATES ; do
        # Only archives: a repository URL would "download" as an HTML page
        [[ "$URL" =~ \.(tar\.gz|tgz|tar\.bz2|tar\.xz|zip)$ ]] || continue
        SHA256=$(timeout 300 nix-prefetch-url "$URL" 2>/dev/null || true)
        [ -n "$SHA256" ] && break
    done
    if [ -z "$SHA256" ] ; then
        echo "error: cannot download any of: $CANDIDATES" >&2
        exit 1
    fi
    entry "${URL##*/}" "$URL" "$SHA256"
done

# SLEPc deps ("--download-arpack", passed by ff-petsc). SLEPc is configured
# after PETSc is built, and it looks for its own archive name, not the
# URL's: self.archive in config/packages/<package>.py of the SLEPc tarball.
# "file name in the download dir" "URL"
SLEPC_DEPS=(
    "arpack-ng-3.9.1.tar.gz https://github.com/opencollab/arpack-ng/archive/3.9.1.tar.gz"
)

for DEP in "${SLEPC_DEPS[@]}" ; do
    read -r NAME URL <<< "$DEP"
    entry "$NAME" "$URL" "$(nix-prefetch-url --name "$NAME" "$URL" 2>/dev/null)"
done

echo ']'
