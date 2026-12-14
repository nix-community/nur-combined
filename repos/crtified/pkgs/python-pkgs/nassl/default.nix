{
  lib,
  stdenv,
  fetchurl,
  fetchFromGitHub,
  buildPythonPackage,
  pytestCheckHook,
  setuptools,
  perl,
}:

# nassl is an OpenSSL wrapper for Python that ships its own statically linked
# copies of OpenSSL (1.0.2, 1.1.1 and 4.0.0) plus zlib; it cannot use the
# system's OpenSSL because it deliberately exposes legacy protocols and ciphers.
# See build_config.py upstream for the canonical build recipe.
let
  zlibSrc = fetchurl {
    url = "https://www.zlib.net/fossils/zlib-1.3.2.tar.gz";
    hash = "sha256-uzKaCizQJ00FUZ1hxmfAYuBpkNcuEl7i36jeZPARnRY=";
  };

  openssl_1_0_2_src = fetchurl {
    url = "https://github.com/openssl/openssl/archive/OpenSSL_1_0_2e.tar.gz";
    hash = "sha256-n0NNNogln8lt6/mwqIHxdPNMl6SCfj+136x0AW5bXFo=";
  };

  openssl_1_1_1_src = fetchurl {
    url = "https://github.com/openssl/openssl/archive/OpenSSL_1_1_1w.tar.gz";
    hash = "sha256-ITDowvs7edEIYYb3jlnovI0aau3xerOQf0y5riCRjEE=";
  };

  openssl_4_0_0_src = fetchurl {
    url = "https://github.com/openssl/openssl/archive/openssl-4.0.0.tar.gz";
    hash = "sha256-5MQkhwF41jRsEjclVnQixxMYFvQdO3FnE3ALhM7eDu8=";
  };

  opensslTarget =
    if stdenv.hostPlatform.isDarwin then
      if stdenv.hostPlatform.isAarch64 then "darwin64-arm64-cc" else "darwin64-x86_64-cc"
    else if stdenv.hostPlatform.isAarch64 then
      "linux-aarch64"
    else if stdenv.hostPlatform.isAarch32 then
      "linux-armv4"
    else if stdenv.hostPlatform.isx86_64 then
      "linux-x86_64"
    else
      "linux-elf";

  # OpenSSL 1.0.2 has no darwin64-arm64 target; upstream builds it as linux-aarch64 instead.
  openssl_1_0_2_target =
    if stdenv.hostPlatform.isDarwin && stdenv.hostPlatform.isAarch64 then
      "linux-aarch64"
    else
      opensslTarget;
in
buildPythonPackage rec {
  pname = "nassl";
  version = "7.0.0";
  format = "setuptools";

  src = fetchFromGitHub {
    owner = "nabla-c0d3";
    repo = "nassl";
    tag = version;
    hash = "sha256-ralQNmEZLvorGwNqKdLiEJOgw2W3WvY+UkEH/rGKXz8=";
  };

  nativeBuildInputs = [ perl ];

  # build_config.py resolves the C libraries relative to the repository root.
  preBuild = ''
    mkdir -p deps
    tar xzf ${zlibSrc} -C deps
    tar xzf ${openssl_1_0_2_src} -C deps
    tar xzf ${openssl_1_1_1_src} -C deps
    tar xzf ${openssl_4_0_0_src} -C deps

    zlibDir=$PWD/deps/zlib-1.3.2
    (
      cd "$zlibDir"
      CFLAGS="-fPIC" ./configure --static
      make -j"$NIX_BUILD_CORES"
    )

    # OpenSSL 4.0.0 ships a perlasm script that fails to close its pipe to
    # arm-xlate.pl; apply the same workaround as upstream's build_config.py.
    sve2=deps/openssl-openssl-4.0.0/crypto/poly1305/asm/poly1305-armv9-sve2.pl
    sed -i 's/^ STDOUT or die/close STDOUT or die/' "$sve2"

    build_openssl() {
      local dir="$1" target="$2" configureArgs="$3" makeTarget="$4"
      (
        cd "deps/$dir"
        perl Configure "$target" \
          zlib no-zlib-dynamic no-shared \
          --with-zlib-include="$zlibDir" --with-zlib-lib="$zlibDir" \
          $configureArgs -fPIC
        make -j"$NIX_BUILD_CORES" $makeTarget
      )
    }

    build_openssl openssl-OpenSSL_1_0_2e ${openssl_1_0_2_target} \
      "enable-rc5 enable-md2 enable-gost enable-cast enable-idea enable-ripemd enable-mdc2 no-asm" build_libs
    build_openssl openssl-OpenSSL_1_1_1w ${opensslTarget} \
      "enable-rc5 enable-md2 enable-gost enable-cast enable-idea enable-ripemd enable-mdc2 enable-weak-ssl-ciphers enable-tls1_3 no-async" build_libs
    build_openssl openssl-openssl-4.0.0 ${opensslTarget} \
      "enable-weak-ssl-ciphers enable-rc5 enable-md2 enable-tls-deprecated-ec enable-ec_explicit_curves no-async" build_libs
  '';

  nativeCheckInputs = [ pytestCheckHook ];

  preCheck = ''
    # The test suite spawns the OpenSSL s_server binaries; build those too.
    for d in deps/openssl-OpenSSL_1_0_2e deps/openssl-OpenSSL_1_1_1w deps/openssl-openssl-4.0.0; do
      make -C "$d" -j"$NIX_BUILD_CORES" all
    done
    # Tests import the extensions from the source tree rather than site-packages.
    python setup.py build_ext -i
  '';

  disabledTests = [
    # Require network access to www.google.com.
    "Online"
  ];

  pythonImportsCheck = [
    "nassl"
    "nassl.openssl_1_0_2._nassl"
    "nassl.openssl_1_1_1._nassl"
    "nassl.openssl_4_0_0._nassl"
    "nassl.openssl_1_1_1.ssl_client"
  ];

  meta = with lib; {
    description = "Experimental OpenSSL wrapper for Python and SSLyze";
    homepage = "https://github.com/nabla-c0d3/nassl";
    license = licenses.agpl3Plus;
    maintainers = [ ];
    platforms = platforms.unix;
  };
}
