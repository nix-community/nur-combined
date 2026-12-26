{
  lib,
  beamPackages,
  fetchFromForgejo,
  cmake,
  pkg-config,
  writableTmpDirAsHomeHook,
  file,
  vips,
  glib,
  exiftool,
  imagemagick,
  ffmpeg-headless,
  nixosTests,
  nix-update-script,
}:

beamPackages.mixRelease rec {
  pname = "pleroma";
  version = "2.12.0";

  src = fetchFromForgejo {
    domain = "git.pleroma.social";
    owner = "pleroma";
    repo = "pleroma";
    rev = "v${version}";
    hash = "sha256-td2g84ZeuxXfCvEd1qL2niz0dVDrPQnE/l2jB5XpNso=";
  };

  patches = [
    ./Revert-Config-Restrict-permissions-of-OTP-config.patch
    ./Search-Add-pgroonga.patch
    ./Set-fetch-emoji-timeout-to-120s.patch
  ];

  postPatch = ''
    # Backport https://github.com/akash-akya/vix/pull/235 for libvips 8.19.
    # Vix already skips optional arguments with unsupported types.
    substituteInPlace "$MIX_DEPS_PATH/vix/c_src/g_object/g_param_spec.c" \
      --replace-fail 'G_IS_PARAM_SPEC_OBJECT(pspec))' \
        'G_IS_PARAM_SPEC_OBJECT(pspec) || G_IS_PARAM_SPEC_POINTER(pspec))'

    # Clang rejects the write-only global under -Werror.
    substituteInPlace "$MIX_DEPS_PATH/vix/c_src/vips_operation.c" \
      --replace-fail 'static ERL_NIF_TERM ATOM_VIPS_ARGUMENT_NONE;' "" \
      --replace-fail 'ATOM_VIPS_ARGUMENT_NONE = make_atom' 'make_atom'
  '';

  nativeBuildInputs = [
    cmake
    pkg-config
    writableTmpDirAsHomeHook
  ];
  buildInputs = [
    file
    vips
    glib.dev
  ];

  mixFodDeps = beamPackages.fetchMixDeps {
    pname = "mix-deps-${pname}";
    inherit src version;
    hash = "sha256-/eYPCDBItpQkpI99qixbnug4W8OWVL5pJujwbBFwc28=";

    postInstall = ''
      substituteInPlace "$out/http_signatures/mix.exs" \
        --replace-fail ":logger" ":logger, :public_key"

      # Pleroma adds some things to the `mime` package's configuration, which
      # requires it to be recompiled. However, we can't just recompile things
      # like we would on other systems. Therefore, we need to add it to mime's
      # compile-time config too, and also in every package that depends on
      # mime, directly or indirectly. We take the lazy way out and just add it
      # to every dependency – it won't make a difference in packages that don't
      # depend on `mime`.
      for dep in "$out/"*; do
        mkdir -p "$dep/config"
        cat ${./mime.exs} >>"$dep/config/config.exs"
      done
    '';
  };

  dontUseCmakeConfigure = true;

  env.VIX_COMPILATION_MODE = "PLATFORM_PROVIDED_LIBVIPS";

  postBuild = ''
    # Digest and compress static files
    rm -f priv/static/READ_THIS_BEFORE_TOUCHING_FILES_HERE
    mix do deps.loadpaths --no-deps-check, phx.digest --no-compile
  '';

  postInstall = ''
    for f in $(find $out/bin/ -type f -executable); do
      wrapProgram "$f" \
        --prefix PATH : ${
          lib.makeBinPath [
            exiftool
            imagemagick
            ffmpeg-headless
          ]
        }
    done
  '';

  passthru = {
    tests.pleroma = nixosTests.pleroma;

    inherit mixFodDeps;

    # Used to make sure the service uses the same version of elixir as
    # the package
    elixirPackage = beamPackages.elixir;

    updateScript = nix-update-script {
      extraArgs = [
        "--url=https://git.pleroma.social/pleroma/pleroma.git"
        "--version-regex=^v(2\\..*)$"
      ];
    };
  };

  meta = {
    description = "ActivityPub microblogging server";
    homepage = "https://pleroma.social";
    license = lib.licenses.agpl3Only;
    maintainers = with lib.maintainers; [ xyenon ];
    platforms = lib.platforms.unix;
    broken = lib.versionOlder beamPackages.erlang.version "27.0.0";
  };
}
