{
  lib,
  fetchFromGitHub,
  fetchpatch2,
  stdenv,
  meson,
  ninja,
  pkg-config,
  systemdLibs,
  libeconf,
  libxslt,
  docbook-xsl-ns,
  nix-update-script,
  testers,
  validatePkgConfig,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "exec0";
  version = "0.2-unstable-2026-11-27";
  strictDeps = true;
  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "thkukuk";
    repo = "exec0";
    rev = "44935383767d246651e4222f5f7a0c4128d3f264";
    hash = "sha256-ZTkUW875EYgtGTEWobQ9bg+Cjz7jkK5S5U7GXKLP6Ok=";
  };

  patches = [
    # ptybroker: continue forwarding when session ends with unread input
    # "PTY forwarding failed: Broken pipe" (and lost output) when a short command
    # exits while terminal input is still in flight
    (fetchpatch2 {
      name = "ptybroker-continue-forwarding.patch";
      url = "https://github.com/thkukuk/exec0/commit/bea825d140e752d50a43a1af05b7586d6aa445f3.patch?full_index=true";
      hash = "sha256-8KMLtRQy71I2vTMEq9k5nzPTPN5QgP8NSfljoweV548=";
    })
  ];

  # Install the exec0 binary
  postPatch = ''
    substituteInPlace meson.build \
      --replace-fail "install : false)" "install : true)"
  '';

  nativeBuildInputs = [
    meson
    ninja
    pkg-config
    libxslt
    docbook-xsl-ns
  ];

  buildInputs = [
    systemdLibs
    libeconf
  ];

  mesonFlags = [
    (lib.mesonEnable "man" true)
    (lib.mesonBool "pkexec-compat" true)
    (lib.mesonBool "su-compat" true)
    (lib.mesonBool "sudo-compat" true)
  ];

  nativeInstallCheckInputs = [ validatePkgConfig ];
  doInstallCheck = true;

  passthru = {
    updateScript = nix-update-script {
      extraArgs = [ "--version=branch" ];
    };
    tests.pkg-config = testers.hasPkgConfigModules {
      package = finalAttrs.finalPackage;
    };
  };

  meta = {
    description = "Run commands as another user via systemd-ptybrokerd and polkit, without setuid";
    homepage = "https://github.com/thkukuk/exec0";
    license = lib.licenses.AND [
      lib.licenses.gpl2Plus
      lib.licenses.lgpl21Plus
    ];
    mainProgram = "exec0";
    platforms = lib.platforms.linux;
    pkgConfigModules = [ "libexec0" ];
  };
})
