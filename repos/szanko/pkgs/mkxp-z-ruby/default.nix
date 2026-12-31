# Ruby 3.1 as mkxp-z embeds it: patched (class redefinition, etc.), static,
# with all extensions linked in. Mirrors mkxp-z's subprojects/ruby-3.1 wrap
# and installs a ruby-3.1.pc for mkxp-z's `ruby_system` option.
{
  lib,
  stdenv,
  fetchFromGitHub,
  fetchurl,
  ruby,
  bison,
  pkg-config,
  libffi,
  libyaml,
  zlib,
}:

let
  mkxpSrc = import ../mkxp-z/source.nix { inherit fetchFromGitHub; };
  packagefiles = "${mkxpSrc}/subprojects/packagefiles";

  # diff_files of subprojects/ruby-3.1.wrap, in order (listed here instead of
  # parsed from the wrap to avoid import-from-derivation)
  wrapPatches = map (p: "ruby-3.1-${p}.patch") [
    "alignof"
    "bison"
    "bsd"
    "bundle"
    "ccache"
    "darwin-in6"
    "deps"
    "disable-lto-for-link-tests"
    "dllexport"
    "exp"
    "extmk"
    "fake"
    "init"
    "libruby-static"
    "libs"
    "pkg-config"
    "program"
    "random"
    "rbinstall"
    "reconfig"
    "round"
    "verbose"
    "win32-winnt"
    "windows-arm64"
    "windows-builtin-setjmp"
    "mkxp-z-patches"
    "clock-gettime"
    "mkxp-z-patches-windows-libs"
  ];
in
stdenv.mkDerivation (finalAttrs: {
  pname = "mkxp-z-ruby";
  version = "3.1.3";

  src = fetchurl {
    url = "https://github.com/ruby/ruby/archive/refs/tags/v${lib.replaceStrings [ "." ] [ "_" ] finalAttrs.version}.tar.gz";
    hash = "sha256-yH/EeJIzrZDLG4ZeVHolfTwVs+jmkYsVMZfh7U5HIms=";
  };

  # Like meson: copy the patch_directory over the source (it carries a
  # pre-generated configure), then apply the wrap's diff_files
  postPatch = ''
    cp -r --no-preserve=mode ${packagefiles}/ruby-3.1/. .
    chmod +x configure tool/config.guess tool/config.sub
    for p in ${lib.concatStringsSep " " wrapPatches}; do
      echo "applying $p"
      patch -p1 < ${packagefiles}/$p
    done
    patchShebangs tool configure
  '';

  # mkxp-z's patches (fake.rb, the fiddle libffi probe) assume an
  # out-of-tree build with an absolute source directory
  preConfigure = ''
    configureScript=$PWD/configure
    mkdir build
    cd build
  '';

  nativeBuildInputs = [
    ruby # baseruby
    bison
    pkg-config
  ];

  buildInputs = [
    libffi
    libyaml
    zlib
  ];

  configureFlags = [
    "--with-rubyhdrdir=${placeholder "out"}/include"
    "--with-rubyarchhdrdir=${placeholder "out"}/include"
    "--with-baseruby=${lib.getExe ruby}"
    "--with-soname=ruby"
    "--disable-shared"
    "--disable-install-doc"
    "--with-out-ext=openssl,readline,dbm,gdbm,-test-/*"
    "--with-static-linked-ext"
    "--disable-rubygems"
    "--without-gmp"
    "--enable-mkmf-verbose"
  ];

  env = {
    CONFIG_SITE = " ";
    MKXP_LIBGCC = "-lgcc";
    MKXP_DISABLE_LTO_FOR_LINK_TESTS = "no";
    YACC = "bison";
    ac_cv_func___builtin_setjmp = "no";
    ac_cv_func_crypt = "no";
    ac_cv_func_crypt_r = "no";
    ac_cv_header_crypt_h = "no";
    ac_cv_lib_crypt_crypt = "no";
    ac_cv_lib_z_uncompress = "yes";
    rb_cv_broken_crypt = "no";
    rb_cv_gcc_atomic_builtins = "yes";
    rb_cv_gcc_sync_builtins = "no";
    # what mkxp-z's meson passes (subprojects/common); Ruby 3.1 predates C23
    CFLAGS = "-std=gnu11 -fPIC";
    CXXFLAGS = "-std=gnu++14 -fPIC";
  };

  enableParallelBuilding = true;

  # make install leaves out the extension archives and their init objects,
  # which a static Ruby with --with-static-linked-ext needs at link time
  postInstall = ''
    archives=$out/lib/mkxp-z-ruby
    mkdir -p $archives $out/lib/pkgconfig
    exts=""
    while IFS= read -r a; do
      dest=$archives/ext/$a
      install -Dm644 "ext/$a" "$dest"
      exts="$exts $dest"
    done < <(cd ext && find . -name '*.a' ! -name extinit.a -printf '%P\n' | sort)
    install -Dm644 ext/extinit.a $archives/extinit.a
    install -Dm644 enc/encinit.a $archives/encinit.a
    install -Dm644 enc/libenc.a $archives/libenc.a
    install -Dm644 enc/libtrans.a $archives/libtrans.a

    cat > $out/lib/pkgconfig/ruby-3.1.pc <<PC
    prefix=$out
    libdir=$out/lib
    includedir=$out/include
    rubylibdir=$out/lib/ruby/3.1.0

    Name: Ruby
    Description: Object Oriented Script Language (mkxp-z flavour, static)
    Version: ${finalAttrs.version}
    Requires.private: libffi yaml-0.1 zlib
    Libs: -rdynamic $archives/extinit.a$exts $archives/encinit.a $archives/libenc.a $archives/libtrans.a $out/lib/libruby-static.a -lffi -lyaml -lz -lm -lpthread -ldl -lrt -latomic
    Cflags: -I$out/include
    PC
  '';

  meta = {
    description = "Ruby 3.1 with the patches mkxp-z embeds, built statically";
    homepage = "https://github.com/mkxp-z/mkxp-z";
    license = [
      lib.licenses.ruby
      lib.licenses.bsd2
    ];
    maintainers =
      let
        m = lib.maintainers or { };
      in
      lib.optionals (m ? szanko) [ m.szanko ];
    platforms = lib.platforms.linux;
  };
})
