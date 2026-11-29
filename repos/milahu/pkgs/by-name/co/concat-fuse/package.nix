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

# based on https://github.com/concat-fuse/concat-fuse/blob/master/flake.nix
stdenv.mkDerivation (finalAttrs: {
  pname = "concat-fuse";
  version = "0.3.3-dev-6a9ccc4";
  __structuredAttrs = true;
  strictDeps = true;

  src = fetchFromGitHub {
    owner = "concat-fuse";
    repo = "concat-fuse";
    # no. git tags are outdated by 10 years
    # tag = "v${finalAttrs.version}";
    rev = "6a9ccc4f31de08fe6b55884c91a444071ca4229b";
    hash = "sha256-k9tbECsaCqegg+RT4O8E33rrAlz9NIVYDJhE33An0SA=";
  };

  postPatch = ''
    substituteInPlace cfconcat.py \
      --replace-fail \
        'self.concat_fuse_exe = "concat-fuse"' \
        'self.concat_fuse_exe = "'$out'/bin/concat-fuse"' \
      --replace-fail \
        'subprocess.check_call(["fusermount3"' \
        'subprocess.check_call(["/run/wrappers/bin/fusermount3"'
  '';

  nativeBuildInputs = [
    cmake
    pkg-config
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
