{
  lib,
  pkgsCross,
  fetchFromGitHub,
  fetchurl,
  cmake,
  ninja,
  gnu-efi,
  nix,
  nix-update-script,
  curl,
  git,
  python3,
  writeShellApplication,
  zfs-uefi,
}:

let
  version = "20230328-unstable-2024-06-23";
  rev = "7402412537678e46f40613a7a4a73644a2d0f68c";
  # PR #143 enables Hyper-V hypercalls; PR #144 adds Windows 11 24H2 support.
  pr143Rev = "a82384ecab12cfa095ad3a2c2afda4a66cf2bca2";
  pr144Rev = "c830ce7c5cea88c174f95a9d9758d68cbd570873";
  mingw = pkgsCross.mingw-msvcrt-x86_64;
  src = fetchFromGitHub {
    owner = "maharmstone";
    repo = "quibble";
    inherit rev;
    fetchSubmodules = true;
    hash = "sha256-4xT7adK0v52coMvDPJ8nhXOyBWgMJ0o21R1QGRG4zZ4=";
  };

  hypercallPatch = fetchurl {
    url = "https://github.com/maharmstone/quibble/compare/${rev}...${pr143Rev}.patch";
    hash = "sha256-w8HZcS2QmsXeo2eOKF8bGGEonTbR2mHpUmI/PqHRBOE=";
  };

  windows11Patch = fetchurl {
    url = "https://github.com/maharmstone/quibble/compare/${pr143Rev}...${pr144Rev}.patch";
    hash = "sha256-p2nrZv7I5GDs7vSPeAcqk0pFkAVEybYBUnnvf2ZRyrw=";
  };

  # Quibble's upstream dummy runtime disables FreeType recovery and several
  # string/printf functions. Replace those dummies with the local freestanding
  # runtime so font parsing and error paths work normally.
  runtime = mingw.stdenv.mkDerivation {
    pname = "quibble-runtime";
    inherit version;
    dontUnpack = true;

    buildPhase = ''
      runHook preBuild
      $CXX -c ${./compat.cpp} -o compat.o -ffreestanding -fno-stack-protector -fno-exceptions
      $CC -c ${./setjmp.S} -o setjmp.o
      $AR rcs libquibble-rt.a compat.o setjmp.o
      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      install -Dm644 libquibble-rt.a $out/lib/libquibble-rt.a
      runHook postInstall
    '';
  };
in
mingw.stdenv.mkDerivation {
  pname = "quibble";
  inherit version;
  inherit src;

  nativeBuildInputs = [
    cmake
    ninja
  ];

  # Upstream's CMakeLists looks for gnu-efi under /usr/include/efi, which is not
  # available in the build sandbox.
  NIX_CFLAGS_COMPILE = "-D_CRTIMP= -I${gnu-efi}/include/efi -I${gnu-efi}/include/efi/x86_64";

  hardeningDisable = [ "all" ];

  patches = [
    ./nix.patch
    hypercallPatch
    windows11Patch
    ./apisets.patch
    ./security-cookie.patch
    ./print-dummies.patch
  ];

  postInstall = ''
    install -Dm644 ${zfs-uefi}/share/zfs-uefi/zfs.efi $out/share/quibble/drivers/zfs.efi
    install -Dm644 ${zfs-uefi}/share/zfs-uefi/LICENCE $out/share/quibble/drivers/zfs-efi-LICENCE
  '';

  # Upstream's own preset; the freestanding link flags and the runtime archive
  # hook are part of nix.patch, so the toolchain file stays upstream's.
  cmakeFlags = [
    "-DCMAKE_TOOLCHAIN_FILE=../mingw-amd64.cmake"
    "-DCMAKE_POLICY_VERSION_MINIMUM=3.5"
    "-DQUIBBLE_RT_ARCHIVE=${runtime}/lib/libquibble-rt.a"
  ];

  installPhase = ''
    runHook preInstall

    install -Dm644 quibble.efi $out/share/quibble/quibble.efi
    install -Dm644 btrfs/btrfs.efi $out/share/quibble/drivers/btrfs.efi
    install -Dm644 ntfs/ntfs.efi $out/share/quibble/drivers/ntfs.efi
    install -Dm644 ${src}/README.md $out/share/quibble/README.md
    install -Dm644 ${src}/LICENCE $out/share/quibble/LICENCE
    install -Dm644 ${src}/font.ttf $out/share/quibble/font.ttf

    runHook postInstall
  '';

  passthru.updateScript = writeShellApplication {
    name = "update-quibble";
    runtimeInputs = [
      curl
      git
      nix
      python3
      zfs-uefi.passthru.updateScript
    ];
    text = ''
      export UPDATE_NIX_ATTR_PATH="quibble"
      ${
        lib.escapeShellArgs (nix-update-script {
          extraArgs = [ "--version=branch" ];
        })
      } "$@"

      # Quibble has no release tags. Use the CMake project version as the
      # stable prefix instead of nix-update's fallback of 0.
      source_path=$(nix build .#quibble.src --no-link --print-out-paths)
      python3 - "$source_path" <<'PY'
      import pathlib
      import re
      import sys

      source = pathlib.Path(sys.argv[1])
      cmake = (source / "CMakeLists.txt").read_text()
      base = re.search(r"project\(quibble VERSION ([0-9.]+)\)", cmake).group(1)

      package = pathlib.Path("by-name/qu/quibble/package.nix")
      text = package.read_text()
      text = re.sub(
          r'(?m)^  version = "[^"]*-unstable-([0-9-]+)";',
          lambda m: f'  version = "{base}-unstable-{m.group(1)}";',
          text,
      )
      package.write_text(text)
      PY

      package=by-name/qu/quibble/package.nix
      repo=https://github.com/maharmstone/quibble
      base_rev=$(sed -n 's/^  rev = "\([0-9a-f]*\)";/\1/p' "$package")
      pr143_rev=$(git ls-remote "$repo" refs/pull/143/head | cut -f1)
      pr144_rev=$(git ls-remote "$repo" refs/pull/144/head | cut -f1)
      if [ -z "$base_rev" ] || [ -z "$pr143_rev" ] || [ -z "$pr144_rev" ]; then
        echo "could not resolve Quibble source and PR revisions" >&2
        exit 1
      fi

      tmp=$(mktemp -d)
      trap 'rm -rf "$tmp"' EXIT
      curl -fsSL "$repo/compare/$base_rev...$pr143_rev.patch" -o "$tmp/pr143.patch"
      curl -fsSL "$repo/compare/$pr143_rev...$pr144_rev.patch" -o "$tmp/pr144.patch"
      pr143_hash=$(nix hash file --type sha256 --sri "$tmp/pr143.patch")
      pr144_hash=$(nix hash file --type sha256 --sri "$tmp/pr144.patch")

      python3 - "$package" "$pr143_rev" "$pr143_hash" "$pr144_rev" "$pr144_hash" <<'PY'
      import pathlib
      import re
      import sys

      package = pathlib.Path(sys.argv[1])
      pr143_rev, pr143_hash, pr144_rev, pr144_hash = sys.argv[2:]
      text = package.read_text()
      replacements = [
          (r'(?m)^  pr143Rev = "[0-9a-f]+";', f'  pr143Rev = "{pr143_rev}";'),
          (r'(?m)^  pr144Rev = "[0-9a-f]+";', f'  pr144Rev = "{pr144_rev}";'),
          (r'(?s)(hypercallPatch = fetchurl \{.*?hash = ")[^"]+(";)', rf'\g<1>{pr143_hash}\2'),
          (r'(?s)(windows11Patch = fetchurl \{.*?hash = ")[^"]+(";)', rf'\g<1>{pr144_hash}\2'),
      ]
      for pattern, replacement in replacements:
          text, count = re.subn(pattern, replacement, text, count=1)
          if count != 1:
              raise SystemExit(f"could not update package pin: {pattern}")
      package.write_text(text)
      PY

      update-zfs-uefi "$@"
    '';
  };

  meta = {
    description = "Open-source UEFI bootloader for Windows XP through Windows 11 24H2, with ZFS support";
    longDescription = ''
      Quibble boots Windows from UEFI, including Windows 11 24H2. This package
      combines the Windows 11 loader fixes, the freestanding runtime, and the
      `zfs.efi` driver from `zfs-uefi`.

      Installing it: the loader reads `freeldr.ini` and `font.ttf` from the
      directory the EFI image itself was loaded from, so `quibble.efi`,
      `freeldr.ini` and `font.ttf` have to sit together (for example
      `\EFI\BOOT\` with `quibble.efi` renamed to `BOOTX64.EFI`), with the
      `drivers/` directory next to them. Upstream's source tree ships no
      `freeldr.ini`; write one with a `[FREELOADER]` section and one
      `SystemPath=multi(0)disk(0)rdisk(0)partition(N)\Windows` entry per
      operating system. ZFS pools must stay within the driver's supported
      read-only feature set; encrypted AES-256-GCM datasets are supported,
      while gzip and zstd compression are not yet supported. `OpenZFS.sys`
      must be configured as a boot-start driver in the Windows SYSTEM hive.
    '';
    homepage = "https://github.com/maharmstone/quibble";
    license = lib.licenses.lgpl3Only;
    # hostPlatform is Windows when cross-compiling; omit platforms so nixpkgs
    # does not reject this nested drv during the native package-set eval.
  };
}
