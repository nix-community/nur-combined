{
  stdenv,
  lib,
  fetchurl,
  fetchFromGitHub,
  autoreconfHook,
  writeScript,
  bison,
  flex,
  unzip,
  cmake,
  python3,
  gnutar,
  gfortran,
  wget,
  git,
  perl,
  which,
  pkg-config,

  freeglut,
  libGL,
  libGLU,
  hdf5,
  gsl,
  blas,
  lapack,
}:

let
  # There's no network during nix-build, so the 3rdparty/getall script won't
  # work. Instead we write a dummy with only the package names as comments,
  # because they are used by some makefiles.
  fakeGetall = lib.pipe (import ./3rdparty.nix) [
    (map ({ name, ... }: "# '${name}'"))
    (lib.concatStringsSep "\n")
    (writeScript "getall")
  ];

  # We pre-download all external dependencies and put them in 3rdparty/pkg/.
  # Some packages also need patching.
  externalLibs =
    let
      # don't remove root folder in tarfile
      keepStructure = {
        unpackPhase = "${gnutar}/bin/tar -xzf $src";
      };
      patchShebangs = {
        nativeBuildInputs = [
          perl
          python3
        ];
        postPatch = "patchShebangs .";
      };

      # Unpack tarfile, apply overrides, repack
      mkOverride =
        src:
        stdenv.mkDerivation (
          {
            inherit (src) name;
            inherit src;
            dontConfigure = true;
            dontInstall = true;
            buildPhase = "tar -czf $out .";
          }
          // overrides."${src.name}"
        );

      # Keyed by file name in 3rdparty.nix. These are PETSc downloads whose
      # build scripts use /usr/bin/env or /bin/rm, absent from the sandbox.
      overrides = {
        # mmg
        "v5.8.0.tar.gz" = keepStructure // patchShebangs;
        # parmmg
        "v1.5.0.tar.gz" = keepStructure // patchShebangs;
        # hypre
        "85b779557005b2eb94c231c1b516e988b87f4e53.tar.gz" =
          keepStructure
          // patchShebangs
          // {
            prePatch = ''
              substituteInPlace */src/docs/Makefile */src/docs/ref-manual/Makefile \
                --replace-fail '/bin/rm' rm
            '';
          };
      };
    in
    lib.pipe (import ./3rdparty.nix) [
      (map (
        {
          name,
          url,
          sha256,
        }:
        let
          src = fetchurl { inherit url sha256; };
          pkg = if lib.hasAttr name overrides then mkOverride src else src;
        in
        "cp ${pkg} ./3rdparty/pkg/${name}"
      ))
      (lib.concatStringsSep "\n")
    ];
in

stdenv.mkDerivation rec {
  pname = "freefem";
  # Regenerate 3rdparty.nix when changing this: pkgs/freefem/update.sh v<version>
  version = "4.17";

  src = fetchFromGitHub {
    owner = "FreeFem";
    repo = "FreeFem-sources";
    tag = "v${version}";
    hash = "sha256-tfF6eBstV4ac2+ZSQDZxSkGMcEC6ztaehzb9fcvSsAQ=";
  };

  patches = [ ./shebangs.patch ];

  postPatch = ''
    patchShebangs .

    sed -i '/chown/d' ./3rdparty/ff-petsc/Makefile

    # use pre-downloaded dependencies
    substituteInPlace ./3rdparty/ff-petsc/Makefile \
      --replace-fail '~/.petsc_pkg' "$(pwd)/3rdparty/pkg"
  '';

  nativeBuildInputs = [
    autoreconfHook
    bison
    flex
    cmake
    pkg-config
    python3
    gfortran
    unzip
    wget
    git
    perl
    which
  ];

  dontUseCmakeConfigure = true;

  buildInputs = [
    (hdf5.override {
      cppSupport = true;
      fortranSupport = true;
    }).dev
    gsl
    # Without a system BLAS, FreeFem compiles its own OpenBLAS (3rdparty/blas)
    # and PETSc downloads and compiles another one
    blas
    lapack

    freeglut.dev
    libGL.dev
    libGLU.dev
  ];

  enableParallelBuilding = true;

  # Link only the libraries a binary uses, like Ubuntu's toolchain, where
  # upstream's CI runs. Otherwise SLEPc's serial ARPACK and the plugins
  # record a dependency on PETSc's MPICH, whose mpi_bcast_ then takes the
  # place of the fake one in sequential MUMPS (mumps-seq), and every
  # sequential MUMPS and Ipopt test dies with "Invalid communicator".
  env.NIX_LDFLAGS_BEFORE = "--as-needed";

  preConfigure = ''
    configureFlagsArray=(
      --enable-download
      --enable-optim
      --enable-generic
      --enable-opengl
      --enable-summary
      --disable-openblas
    )
  '';

  postConfigure = ''
    mkdir ./3rdparty/pkg
    ${externalLibs}

    cp -f ${fakeGetall} ./3rdparty/getall
  '';

  preBuild = ''
    pushd ./3rdparty/ff-petsc
    # PETSc and SLEPc only log details to files, which vanish with the
    # sandbox: show them when this step fails
    if ! make petsc-slepc; then
      for log in petsc-*/configure.log petsc-*/*/lib/petsc/conf/{make,slepc.build}.log; do
        [ -f "$log" ] && { echo "==> tail of $log"; tail -n 60 "$log"; }
      done
      exit 1
    fi
    popd
    ./reconfigure
  '';

  doCheck = true;
  # Upstream's CI recipe: run every test directory even after a failure
  # (-i), then print the logs of the failed tests and fail
  checkPhase = ''
    runHook preCheck
    make check -i
    ./etc/actions/failed_tests_logs.sh
    runHook postCheck
  '';

  meta = {
    description = "High level multiphysics finite element software";
    longDescription = ''
      FreeFEM is a popular 2D and 3D partial differential equations (PDE)
      solver used by thousands of researchers across the world.

      It allows you to easily implement your own physics modules using the
      provided FreeFEM language. FreeFEM offers a large list of finite
      elements, like the Lagrange, Taylor-Hood, etc., usable in the
      continuous and discontinuous Galerkin method framework.
    '';
    homepage = "https://freefem.org";
    changelog = "https://github.com/FreeFem/FreeFem-sources/blob/${src.tag}/CHANGELOG.md";
    platforms = lib.platforms.linux;
    license = lib.licenses.gpl3;
  };
}
