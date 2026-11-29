{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  pkg-config,
  fuse3,
  gtest,
  minizip,
  openssl,
  python3,
  zlib,
  nix-update-script,
}:

let
  # based on https://github.com/Grumbel/tinycmmc/blob/master/tinycmmc.nix
  tinycmmc = stdenv.mkDerivation rec {
    pname = "tinycmmc";
    # https://github.com/Grumbel/tinycmmc/blob/master/VERSION
    version = "0.2.0-dev-70cbc39";
    # no. this is too much work to maintain rev and revCount
    /*
    version =
      let
        baseVersion = "0.2.0-dev";
        revCount = 0;
        rev = "22c77404937829f4b2da539c6c2e0e99545440e8";
        shortRev = builtins.substring 0 7 rev;
      in
      "${baseVersion}.${revCount}+${shortRev}"
    ;
    */

    # no. the gitmodule version of tinycmmc is outdated
    # CMake Error: Compatibility with CMake < 3.5 has been removed from CMake.
    # src = "${finalAttrs.src}/external/tinycmmc";

    src = fetchFromGitHub {
      owner = "Grumbel";
      repo = "tinycmmc";
      # no. git tags are outdated
      # tag = "v${finalAttrs.version}";
      rev = "70cbc39d671bbd6ed13aedb563126a0ce6d03263";
      hash = "sha256-n8H7eQTTGQ0U+/e2uCXemGFd7YILFBRCnar8UxMvlWg=";
    };

    /*
    postUnpack = ''
      sourceVersion="$(<$sourceRoot/VERSION)"
      if [ ${lib.strings.escapeShellArg version} != "$sourceVersion" ]; then
        echo "error: tinycmmc.version is out of sync with tinycmmc.src.version. tinycmmc.version=${version} tinycmmc.src.version=$sourceVersion"
        exit 1
      fi
    '';
    */

    nativeBuildInputs = [
      cmake
    ];

    meta = {
      description = "Tiny CMake Module Collection";
      homepage = "https://github.com/grumbel/tinycmmc";
      license = lib.licenses.zlib;
      maintainers = with lib.maintainers; [ ];
      platforms = lib.platforms.all;
    };
  };
in

# based on https://github.com/concat-fuse/concat-fuse/blob/master/flake.nix
stdenv.mkDerivation (finalAttrs: {
  pname = "concat-fuse";
  version = "0.3.3-dev-2a4a543";
  __structuredAttrs = true;
  strictDeps = true;

  src = fetchFromGitHub {
    owner = "concat-fuse";
    repo = "concat-fuse";
    # no. git tags are outdated by 10 years
    # tag = "v${finalAttrs.version}";
    # https://github.com/concat-fuse/concat-fuse/pull/3
    # fix build with fuse3
    rev = "4e6be1e4850b90e05089433f57cd1e4bafc1bf41";
    hash = "sha256-1qNkgFy4jbGSSolHvQMSVALHDBihYkHyVDja0h+9uZ4=";
    # no. the gitmodule version of tinycmmc is outdated
    # CMake Error: Compatibility with CMake < 3.5 has been removed from CMake.
    # tinycmmc - Tiny CMake Module Collection
    # fetchSubmodules = true;
  };

  # TODO better: add tinycmmc to cmake path
  # fix CMakeLists.txt:
  # include(MaximumWarnings)
  # include(ClangTidy)
  postUnpack = ''
    pushd $sourceRoot
    if [ -e external/tinycmmc ]; then
      rm -rf external/tinycmmc
    fi
    cp -r --no-preserve=owner,mode ${finalAttrs.tinycmmc.src} external/tinycmmc
    popd
  '';

  postPatch = ''
    substituteInPlace cfconcat.py \
      --replace-fail \
        'self.concat_fuse_exe = "concat-fuse"' \
        'self.concat_fuse_exe = "'$out'/bin/concat-fuse"' \
      --replace-fail \
        'subprocess.check_call(["fusermount3"' \
        'subprocess.check_call(["${fuse3}/bin/fusermount3"'
  '';

  inherit tinycmmc;

  nativeBuildInputs = [
    cmake
    pkg-config
    finalAttrs.tinycmmc
  ];

  buildInputs = [
    fuse3
    gtest
    minizip
    openssl
    # for cfconcat
    python3
    zlib
  ];

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Virtual file concatenation FUSE Filesystem";
    homepage = "https://github.com/concat-fuse/concat-fuse";
    license = lib.licenses.gpl3Only;
    maintainers = with lib.maintainers; [ ];
    mainProgram = "concat-fuse";
    platforms = lib.platforms.all;
  };
})
