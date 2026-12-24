{
  lib,
  runCommand,
  fetchFromGitHub,
  fetchurl,
  bubblewrap,
  cacert,
  unzip,
}:
let
  version = "8-unstable-2026-12-19";
  src = fetchFromGitHub {
    owner = "wmww";
    repo = "tawc";
    rev = "dbbb0028b95c229b61c32f65f5d3138e68b210e1";
    hash = "sha256-OXmEm4PGj/rvzCo3f4DYyq12kG82qPxbxEF8GnzzSJw=";
  };

  debian = fetchurl {
    name = "tawc-root.tar.gz";
    url = "https://raw.githubusercontent.com/debuerreotype/docker-debian-artifacts/487d9833dca11a746bb161bf9c7d7277a17c41b3/trixie/slim/oci/blobs/rootfs.tar.gz";
    hash = "sha256-leZ9mmjEmkhRq/P7V8TOR+IGLt67Ft0KS9cRtA83oTs=";
  };
  android =
    file: hash:
    fetchurl {
      url = "https://dl.google.com/android/repository/${file}.zip";
      inherit hash;
    };
  ndk = android "android-ndk-r27c-linux" "sha256-WcL23JZ0O12vXRYmaEZAsgpr0rHYWxMVa5AzN0G61cw=";
  platform = android "platform-36_r02" "sha256-N2BzaaKMW2QLOnmYho1FiY68t3dWWg6F+azzbyljHS4=";
  buildTools = android "build-tools_r35_linux" "sha256-vTpJZpEuuLMO0NALDNprZUO5SdX/4AvqVMBMgeFWHYg=";

  # Upstream's reproducible build relies on fixed paths and Debian's cross toolchain.
  apk =
    runCommand "tawc-${version}.apk"
      {
        nativeBuildInputs = [
          bubblewrap
          unzip
        ];
        outputHash = "sha256-FnXXjcjvtMIpT89JTqcK5bCsW1kPf4iyAAmUumKcNfw=";
        outputHashAlgo = "sha256";
      }
      ''
        mkdir root
        tar xf ${debian} -C root
        cp -r ${src} root/src
        chmod -R u+w root/src
        mkdir -p root/sdk/{platforms,build-tools,ndk}
        unzip -q ${platform} -d root/sdk/platforms
        unzip -q ${buildTools} -d root/sdk/build-tools
        mv root/sdk/build-tools/{android-15,35.0.0}
        unzip -q ${ndk} -d root/sdk/ndk
        mv root/sdk/ndk/{android-ndk-r27c,27.2.12479018}

        bwrap --unshare-user --uid 0 --gid 0 --bind "$PWD/root" / \
          --dev /dev --proc /proc --ro-bind /etc/resolv.conf /etc/resolv.conf \
          --ro-bind ${cacert}/etc/ssl/certs/ca-bundle.crt /cert.pem \
          --chdir /src --clearenv --setenv HOME /root \
          --setenv PATH /root/.cargo/bin:/usr/local/bin:/usr/bin:/usr/sbin:/bin \
          /bin/bash < ${./bootstrap.sh}
        cp root/src/app/build/outputs/apk/release/app-release-unsigned.apk "$out"
      '';
in
runCommand "tawc-${version}"
  {
    passthru = {
      inherit src version;
      applicationIds = [ "me.phie.tawc" ];
    };
    meta = {
      description = "Android Wayland compositor and rootless Linux environment";
      homepage = "https://github.com/wmww/tawc";
      license = lib.licenses.gpl3Only;
      platforms = [ "x86_64-linux" ];
    };
  }
  ''
    install -Dm644 ${apk} "$out/apk/release/tawc-${version}-unsigned.apk"
  ''
