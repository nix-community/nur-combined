{
  lib,
  stdenv,
  fetchFromGitHub,
  fetchFromGitLab,
  fetchurl,
  runCommand,
  meson,
  ninja,
  pkg-config,
  python3,
  python3Packages,
  libepoxy,
  libdrm,
  libgbm,
  libX11,
  expat,
  vulkan-headers,
  vulkan-loader,
  wayland,
  zstd,
  binutils,
  e2fsprogs,
  util-linux,
  lxc,
  kmod,
  nftables,
  dnsmasq,
  iproute2,
  iptables,
  coreutils,
  gnugrep,
  gnused,
  gawk,
  findutils,
  android-tools,
  glibc,
  runtimeShell,
  writeShellApplication,
  curl,
  jq,
  nix,
}:

let
  version = "0.4.0";
  tag = "v${version}";

  waydroidNvidiaSrc = fetchFromGitHub {
    owner = "Shiro836";
    repo = "waydroid-nvidia";
    inherit tag;
    hash = "sha256-l/EPBmGjZ5Vuaz88ZD5bwWiiso7/Gx5iEN7NF8YJXkI=";
  };

  virglrendererNvidia = stdenv.mkDerivation {
    pname = "miodroid-virglrenderer-nvidia";
    inherit version;

    src = fetchFromGitLab {
      domain = "gitlab.freedesktop.org";
      owner = "virgl";
      repo = "virglrenderer";
      rev = "dc35e4db03144f81637c5ad061f61d3334b078fe";
      hash = "sha256-dhu1YNd9cukbUCBXjG3NL95u+lo8br1jap4+/kTAqEY=";
    };

    patches = [
      "${waydroidNvidiaSrc}/patches/virglrenderer/0001-vtest-support-exporting-sync_file-fds-for-venus-sync.patch"
      "${waydroidNvidiaSrc}/patches/virglrenderer/0002-vtest-support-importing-dmabufs-as-blob-resources-fo.patch"
      "${waydroidNvidiaSrc}/patches/virglrenderer/0003-vtest-raise-listen-backlog-to-128.patch"
      "${waydroidNvidiaSrc}/patches/virglrenderer/0004-wip-gpu-alloc-and-global-priority.patch"
    ];

    postPatch = ''
      cp ${waydroidNvidiaSrc}/src/virglrenderer-vtest/vtest_gpu_alloc.c vtest/
      cp ${waydroidNvidiaSrc}/src/virglrenderer-vtest/vtest_gpu_alloc.h vtest/
    '';

    nativeBuildInputs = [
      meson
      ninja
      pkg-config
      python3
      python3Packages.pyyaml
    ];

    buildInputs = [
      libepoxy
      libdrm
      libgbm
      libX11
      expat
      vulkan-headers
      vulkan-loader
      wayland
    ];

    mesonFlags = [
      "-Dvenus=true"
      "-Drender-server-worker=auto"
    ];

    postInstall = ''
      mkdir -p $out/lib/miodroid-nvidia
      mv $out/bin/virgl_test_server $out/lib/miodroid-nvidia/
      mv $out/libexec/virgl_render_server $out/lib/miodroid-nvidia/ 2>/dev/null || \
        mv $out/bin/virgl_render_server $out/lib/miodroid-nvidia/
      cp -L $out/lib/libvirglrenderer.so.1 $out/lib/miodroid-nvidia/
      rm -rf $out/bin $out/libexec
    '';

    meta = {
      description = "Patched virglrenderer Venus server for Miodroid NVIDIA acceleration";
      homepage = "https://github.com/Shiro836/waydroid-nvidia";
      license = lib.licenses.mit;
      platforms = [ "x86_64-linux" ];
    };
  };

  guestTarball = fetchurl {
    name = "waydroid-nvidia-guest-android-x86_64-${tag}.tar.zst";
    url = "https://github.com/Shiro836/waydroid-nvidia/releases/download/${tag}/waydroid-nvidia-guest-android-x86_64-${tag}.tar.zst";
    hash = "sha256-bCVG7xCwjd+yuX7hNKCLryDwYANVC3jnDW0haUxPuwM=";
  };

  guestPrebuiltsTarball = fetchurl {
    name = "waydroid-nvidia-guest-prebuilts-${tag}.tar.zst";
    url = "https://github.com/Shiro836/waydroid-nvidia/releases/download/${tag}/waydroid-nvidia-guest-prebuilts-${tag}.tar.zst";
    hash = "sha256-r82Hjf4X+CIgWqGAOke3HhmCcfnb7Ep8fpF6xWt0YpA=";
  };

  nativeBundleTarball = fetchurl {
    name = "waydroid-nvidia-native-x86_64-${tag}.tar.zst";
    url = "https://github.com/Shiro836/waydroid-nvidia/releases/download/${tag}/waydroid-nvidia-native-x86_64-${tag}.tar.zst";
    hash = "sha256-tu5QPHdRjicjJY8MuchZooH3CCyuVZrcygHMYDl0xIo=";
  };

  vendorZip = fetchurl {
    name = "waydroid-nvidia-vendor-x86_64-${tag}.zip";
    url = "https://github.com/Shiro836/waydroid-nvidia/releases/download/${tag}/waydroid-nvidia-vendor-x86_64-${tag}.zip";
    hash = "sha256-xImZXA8Hn0ICVxzMeROQlTYWG4DIB8GXI5QKCSCo5W0=";
  };

  vendorChannel = fetchurl {
    name = "waydroid-nvidia-vendor-ota-${tag}.json";
    url = "https://github.com/Shiro836/waydroid-nvidia/releases/download/${tag}/waydroid-nvidia-vendor-ota-${tag}.json";
    hash = "sha256-JMKh5swRmHoqmsxxb2psBp0DmbJMZPJapdKXzcBlXXk=";
  };

  # Unpack and hash-verify the prebuilt Android guest + nvidia-prolapse release
  # bundle once in its own derivation with strip/patchELF disabled so Android
  # ELF files stay byte-identical to BUILD-RECORD.json.
  verifiedNvidiaPayload = stdenv.mkDerivation {
    pname = "miodroid-nvidia-payload";
    inherit version;

    dontUnpack = true;
    dontConfigure = true;
    dontBuild = true;
    dontStrip = true;
    dontPatchELF = true;

    nativeBuildInputs = [
      zstd
      python3
    ];

    installPhase = ''
      mkdir -p $out/guest
      tar --zstd -xf ${guestTarball} -C $out/guest --strip-components=1
      tar --zstd -xf ${guestPrebuiltsTarball} -C $out/guest --strip-components=1
      chmod -R u+w $out/guest
      find $out/guest -type d -exec chmod 0755 {} +
      find $out/guest -type f -exec chmod 0644 {} +
      chmod 0755 $out/guest/system/bin/surfaceflinger

      stage_dir=$(mktemp -d)
      vendor_in=$(mktemp -d)
      ln -s ${vendorZip} "$vendor_in/waydroid-nvidia-vendor-x86_64-${tag}.zip"
      ln -s ${vendorChannel} "$vendor_in/waydroid-nvidia-vendor-ota-${tag}.json"
      bash ${waydroidNvidiaSrc}/packaging/native/install-native.sh \
        ${waydroidNvidiaSrc} \
        ${nativeBundleTarball} \
        "$vendor_in/waydroid-nvidia-vendor-x86_64-${tag}.zip" \
        "$vendor_in/waydroid-nvidia-vendor-ota-${tag}.json" \
        "$stage_dir" ${tag}
      cp -a "$stage_dir/usr/lib/waydroid-nvidia/." $out/
      # Deduplicate the 206 MB zip against its already-fetched FOD in the store
      ln -sfn ${vendorZip} "$out/vendor/waydroid-nvidia-vendor-x86_64-${tag}.zip"
      ln -sfn ${vendorChannel} "$out/vendor/waydroid-nvidia-vendor-ota-${tag}.json"
      rm -rf "$stage_dir" "$vendor_in"
    '';

    postFixup = ''
      python3 -I - "$out" "${tag}" <<'PY'
      import hashlib, json, pathlib, sys
      lib, tag = pathlib.Path(sys.argv[1]), sys.argv[2]
      bundle = lib / "native" / "release"
      record = json.loads((bundle / "BUILD-RECORD.json").read_text())
      assert record.get("format") == 2, record.get("format")
      assert record.get("release") == tag, record.get("release")
      for tops, key in ((("payload", "gate"), "files"), (("glibc-shim",), "glibc_shim_files")):
          want = record[key]
          have = {str(p.relative_to(bundle)) for top in tops for p in (bundle / top).rglob("*") if p.is_file()}
          assert have == set(want), f"{key} mismatch: {sorted(have ^ set(want))[:5]}"
          bad = [r for r, d in want.items() if hashlib.sha256((bundle / r).read_bytes()).hexdigest() != d]
          assert not bad, f"{key} sha256 mismatch: {bad[:5]}"
      (channel,) = json.loads((lib / "vendor" / f"waydroid-nvidia-vendor-ota-{tag}.json").read_text())["response"]
      image = lib / "vendor" / channel["filename"]
      h = hashlib.sha256()
      with open(image, "rb") as f:
          for block in iter(lambda: f.read(1 << 20), b""):
              h.update(block)
      assert h.hexdigest() == channel["id"], "vendor image sha256 mismatch"
      PY
    '';
  };

  runtimePackages = [
    binutils # readelf: guest ABI/SONAME verification
    e2fsprogs # debugfs: reads /build.prop and extracts bionic runtime
    util-linux # unshare: 32-bit gate cases run in a fresh PID namespace
    android-tools # simg2img: unsparses sparse Android images before debugfs
    glibc.bin # getconf: glibc_shim.py host glibc version check
    lxc
    kmod
    nftables
    dnsmasq
    iproute2
    iptables
    coreutils
    gnugrep
    gnused
    gawk
    findutils
  ];

  setupPath = lib.makeBinPath runtimePackages;

  wdPython = python3.withPackages (
    ps: with ps; [
      dbus-python
      gbinder-python
      pyclip
      pygobject3
    ]
  );

  updateScript = writeShellApplication {
    name = "update-miodroid-nvidia";
    runtimeInputs = [
      coreutils
      curl
      gnugrep
      gnused
      jq
      nix
      python3
    ];
    text = ''
      nvidia_nix="by-name/mi/miodroid/nvidia.nix"
      images_nix="by-name/mi/miodroid-images/package.nix"
      if [ ! -f "$nvidia_nix" ]; then
        echo "Run update-miodroid-nvidia from the repository root" >&2
        exit 1
      fi

      current=$(sed -n 's/^[[:space:]]*version = "\([^"]*\)";/\1/p' "$nvidia_nix" | head -n1)
      auth=()
      if [ -n "''${GITHUB_TOKEN:-}" ]; then
        auth=(-H "Authorization: Bearer $GITHUB_TOKEN")
      fi
      latest_tag=$(curl -fsSL "''${auth[@]}" "https://api.github.com/repos/Shiro836/waydroid-nvidia/releases" \
        | jq -r '[.[] | select(.prerelease == false and .draft == false) | .tag_name][0]')
      if [ -z "$latest_tag" ] || [ "$latest_tag" = "null" ]; then
        echo "No stable Shiro836/waydroid-nvidia release found" >&2
        exit 1
      fi
      latest="''${latest_tag#v}"
      if [ "$current" = "$latest" ]; then
        echo "miodroid-nvidia is already up to date at v$current"
        exit 0
      fi

      echo "Updating miodroid-nvidia: v$current -> v$latest"
      pins_env=$(curl -fsSL "https://raw.githubusercontent.com/Shiro836/waydroid-nvidia/$latest_tag/packaging/ci/pins.env")
      virgl_rev=$(printf '%s\n' "$pins_env" \
        | sed -n -e 's/^VIRGLRENDERER_COMMIT=\([0-9a-f]\{40\}\).*/\1/p' -e 's/^VIRGL_SHA=\([0-9a-f]\{40\}\).*/\1/p' \
        | head -n1)
      if [ -z "$virgl_rev" ]; then
        echo "Could not parse VIRGLRENDERER_COMMIT from packaging/ci/pins.env" >&2
        exit 1
      fi

      prefetch_sri() {
        local mode="$1" url="$2" raw
        if [ "$mode" = "unpack" ]; then
          raw=$(nix-prefetch-url --unpack --type sha256 "$url")
        else
          raw=$(nix-prefetch-url --type sha256 "$url")
        fi
        nix hash convert --hash-algo sha256 --to sri "$raw"
      }

      base="https://github.com/Shiro836/waydroid-nvidia/releases/download/$latest_tag"
      src_hash=$(prefetch_sri unpack "https://github.com/Shiro836/waydroid-nvidia/archive/refs/tags/$latest_tag.tar.gz")
      virgl_hash=$(prefetch_sri unpack "https://gitlab.freedesktop.org/virgl/virglrenderer/-/archive/$virgl_rev/virglrenderer-$virgl_rev.tar.gz")
      guest_hash=$(prefetch_sri flat "$base/waydroid-nvidia-guest-android-x86_64-$latest_tag.tar.zst")
      prebuilts_hash=$(prefetch_sri flat "$base/waydroid-nvidia-guest-prebuilts-$latest_tag.tar.zst")
      native_hash=$(prefetch_sri flat "$base/waydroid-nvidia-native-x86_64-$latest_tag.tar.zst")
      vendor_hash=$(prefetch_sri flat "$base/waydroid-nvidia-vendor-x86_64-$latest_tag.zip")
      channel_hash=$(prefetch_sri flat "$base/waydroid-nvidia-vendor-ota-$latest_tag.json")

      python3 - "$nvidia_nix" "$images_nix" "$current" "$latest" "$virgl_rev" \
        "$src_hash" "$virgl_hash" "$guest_hash" "$prebuilts_hash" "$native_hash" "$vendor_hash" "$channel_hash" <<'PY'
      from pathlib import Path
      import re, sys

      (nv_file, img_file, old_v, new_v, virgl_rev,
       src_h, virgl_h, guest_h, pre_h, nat_h, ven_h, chan_h) = sys.argv[1:]

      text = Path(nv_file).read_text()
      text = text.replace(f'version = "{old_v}";', f'version = "{new_v}";', 1)
      text = re.sub(r'(repo = "waydroid-nvidia";\s*inherit tag;\s*hash = ")[^"]+(";)', rf'\g<1>{src_h}\2', text, count=1)
      text = re.sub(r'(repo = "virglrenderer";\s*rev = ")[^"]+(";\s*hash = ")[^"]+(";)', rf'\g<1>{virgl_rev}\2{virgl_h}\3', text, count=1)
      for marker, h in (
          ("waydroid-nvidia-guest-android-x86_64-", guest_h),
          ("waydroid-nvidia-guest-prebuilts-", pre_h),
          ("waydroid-nvidia-native-x86_64-", nat_h),
          ("waydroid-nvidia-vendor-x86_64-", ven_h),
          ("waydroid-nvidia-vendor-ota-", chan_h),
      ):
          text = re.sub(rf'(name = "{marker}\$\{{tag\}}[^"]*";\s*url = "[^"]+";\s*hash = ")[^"]+(";)', rf'\g<1>{h}\2', text, count=1)
      Path(nv_file).write_text(text)

      img_text = Path(img_file).read_text()
      img_text = re.sub(
          r'(l20-nvidia = mkImageBundle \{.*?version = "\d+-)v[^"]+(";.*?vendorUrl = "https://github\.com/Shiro836/waydroid-nvidia/releases/download/)v[^/]+/waydroid-nvidia-vendor-x86_64-v[^"]+(\.zip";\s*vendorHash = ")[^"]+(";)',
          rf'\g<1>v{new_v}\2v{new_v}/waydroid-nvidia-vendor-x86_64-v{new_v}\3{ven_h}\4',
          img_text,
          count=1,
          flags=re.S,
      )
      Path(img_file).write_text(img_text)
      PY
    '';
  };
in
{
  inherit
    version
    tag
    waydroidNvidiaSrc
    virglrendererNvidia
    verifiedNvidiaPayload
    vendorZip
    vendorChannel
    runtimePackages
    setupPath
    wdPython
    updateScript
    ;

  # Shell snippet run inside miodroid's postInstall when withNvidia = true.
  installSnippet = ''
    mkdir -p $out/lib/miodroid-nvidia
    cp -L ${virglrendererNvidia}/lib/miodroid-nvidia/* $out/lib/miodroid-nvidia/

    # Copy mutable script trees while symlinking the large immutable verified payloads
    # (guest/, native/release/, vendor/) so we do not duplicate ~340 MB per build.
    ln -s ${verifiedNvidiaPayload}/guest $out/lib/miodroid-nvidia/guest
    ln -s ${verifiedNvidiaPayload}/vendor $out/lib/miodroid-nvidia/vendor
    install -Dm755 ${verifiedNvidiaPayload}/wd-native $out/lib/miodroid-nvidia/wd-native

    mkdir -p $out/lib/miodroid-nvidia/native
    for entry in ${verifiedNvidiaPayload}/native/*; do
      name=$(basename "$entry")
      if [ "$name" = "release" ]; then
        ln -s "$entry" $out/lib/miodroid-nvidia/native/release
      else
        cp -a "$entry" $out/lib/miodroid-nvidia/native/"$name"
      fi
    done
    chmod -R u+w $out/lib/miodroid-nvidia/native $out/lib/miodroid-nvidia/wd-native

    install -Dm755 ${waydroidNvidiaSrc}/packaging/aur/waydroid-nvidia-bin/waydroid-nvidia-setup \
      $out/bin/miodroid-nvidia-setup
    sed -i "1s|^#!/bin/bash$|#!${runtimeShell}|" $out/bin/miodroid-nvidia-setup

    mkdir -p $out/lib/systemd/user $out/lib/tmpfiles.d $out/lib/udev/rules.d
    cat > $out/lib/systemd/user/miodroid-venus.service <<EOF
    [Unit]
    Description=Venus vtest render server for Miodroid NVIDIA

    [Service]
    Environment=RENDER_SERVER_EXEC_PATH=$out/lib/miodroid-nvidia/virgl_render_server
    Environment=LD_LIBRARY_PATH=$out/lib/miodroid-nvidia:${vulkan-loader}/lib:/run/opengl-driver/lib
    ExecStart=$out/lib/miodroid-nvidia/virgl_test_server --venus --multi-clients --socket-path /run/miodroid-venus/venus.sock
    Restart=on-failure
    RestartSec=1

    [Install]
    WantedBy=default.target
    EOF

    cat > $out/lib/tmpfiles.d/miodroid-venus.conf <<'EOF'
    d /run/miodroid-venus 1777 root root -
    EOF

    cp ${waydroidNvidiaSrc}/packaging/aur/waydroid-nvidia-bin/waydroid-nvidia.rules \
      $out/lib/udev/rules.d/70-miodroid-nvidia.rules
    sed 's|waydroid_nvidia|miodroid_nvidia|g; s|waydroid-nvidia|miodroid-nvidia|g' \
      ${waydroidNvidiaSrc}/packaging/aur/waydroid-nvidia-bin/waydroid-nvidia-gpu.rules \
      > $out/lib/udev/rules.d/70-miodroid-nvidia-gpu.rules

    # Adapt Python/shell tools for Miodroid, NixOS, rootless mode, and multi-instance
    ${wdPython}/bin/python3 ${./adapt-nvidia.py} "$out" "${wdPython}/bin/python3" "${setupPath}" "${tag}"

    # Rewrite remaining /usr/lib/waydroid-nvidia, /var/lib/waydroid, and /usr/bin/python3 references in wd-native
    substituteInPlace $out/lib/miodroid-nvidia/wd-native \
      --replace-fail '/usr/lib/waydroid-nvidia' "$out/lib/miodroid-nvidia" \
      --replace-fail '/usr/bin/python3' "${wdPython}/bin/python3" \
      --replace-fail 'WD=/var/lib/waydroid' 'WD=/var/lib/miodroid' \
      --replace-fail 'CONF=/etc/waydroid-nvidia/wd-native.conf' 'CONF=/etc/miodroid-nvidia/wd-native.conf' \
      --replace-fail '"$WD/waydroid.cfg"' '"$WD/miodroid.cfg"'

    # Build-time assertions:
    # 1. Both copies of nvidia_native.py must be byte-identical (verified by dev/source-native at runtime)
    cmp $out/lib/miodroid/tools/helpers/nvidia_native.py \
      $out/lib/miodroid-nvidia/native/waydroid/nvidia_native.py

    # 2. Tripwire on render_override() so modules/miodroid.nix stays in lockstep with upstream
    dropin=$out/share/miodroid-nvidia/systemd/miodroid-container.service.d/source-native.conf
    mkdir -p "$(dirname "$dropin")"
    "${wdPython}/bin/python3" - "$out/lib/miodroid-nvidia/native/dev/source-native" > "$dropin" <<'PY'
    import importlib.machinery, importlib.util, sys
    loader = importlib.machinery.SourceFileLoader("source_native", sys.argv[1])
    spec = importlib.util.spec_from_loader("source_native", loader)
    mod = importlib.util.module_from_spec(spec)
    loader.exec_module(mod)
    assert mod.PACKAGED, "expected PACKAGED=True"
    sys.stdout.write(mod.render_override(None))
    PY
    expected=$(printf '%s\n' \
      '[Unit]' \
      'Wants=sys-subsystem-miodroid_nvidia-render.device' \
      'After=sys-subsystem-miodroid_nvidia-render.device' \
      "" \
      '[Service]' \
      "ExecStartPre=${wdPython}/bin/python3 $out/lib/miodroid-nvidia/native/dev/driver-mode verify-active")
    if [ "$(cat "$dropin")" != "$expected" ]; then
      echo "render_override() output drifted from modules/miodroid.nix:" >&2
      diff -u <(echo "$expected") "$dropin" >&2 || true
      exit 1
    fi
  '';
}
