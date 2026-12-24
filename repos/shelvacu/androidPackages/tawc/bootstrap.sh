set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
echo force-unsafe-io >/etc/dpkg/dpkg.cfg.d/02speed
echo 'APT::Sandbox::User "root";' >/etc/apt/apt.conf.d/99sandbox
sed -i -E "s@http://deb.debian.org/([^ ]+)@https://snapshot.debian.org/archive/\\1/20261224T000000Z/@" /etc/apt/sources.list.d/debian.sources
echo 'Acquire::Check-Valid-Until "false";' >/etc/apt/apt.conf.d/99snapshot
apt-get -o Acquire::https::CaInfo=/cert.pem update
apt-get -o Acquire::https::CaInfo=/cert.pem install -o Acquire::Retries=3 -y --no-install-recommends \
  unzip ca-certificates git openjdk-21-jdk-headless rustup build-essential make pkg-config curl \
  libarchive-tools file meson ninja-build bison autoconf automake libtool \
  libtool-bin libltdl-dev perl python3 python3-libxml2 xsltproc libexpat1-dev \
  libwayland-dev libwayland-bin libwayland-egl-backend-dev wayland-protocols \
  libvulkan-dev patchelf libx11-dev libx11-xcb-dev libxcb1-dev \
  gcc-aarch64-linux-gnu g++-aarch64-linux-gnu binutils-aarch64-linux-gnu \
  libc6-arm64-cross linux-libc-dev-arm64-cross

export TAR_OPTIONS=--no-same-owner ANDROID_HOME=/sdk SOURCE_DATE_EPOCH=1797670216
scripts/fetch-release-deps.sh --offline
sed -i '/^\[toolchain\]$/a profile = "minimal"' rust-toolchain.toml
for attempt in 1 2 3; do
  rustc --version && break
  sleep "$attempt"
done
cargo install cargo-ndk --version 4.1.2 --locked
./gradlew --no-daemon \
  -PtawcGraphics=libhybris,cpu -PtawcMethods=tawcroot \
  -PtawcBootstrapPackages=false :app:assembleRelease
