{
  lib,
  fetchFromGitHub,
  stdenv,
  meson,
  ninja,
  pkg-config,
  systemdLibs,
  libeconf,
  libxslt,
  docbook-xsl-ns,
  nix-update-script,
  nixosTests,
  testers,
  validatePkgConfig,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "exec0";
  version = "0.2-unstable-2026-12-15";
  strictDeps = true;
  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "thkukuk";
    repo = "exec0";
    rev = "bec290f2cb8814906e82c8a7dc35da095d3c7a76";
    hash = "sha256-jQ9jpH5U2RH8iJTM8tjWwS2FTWRqc4oeNm9fWlF/Fsw=";
  };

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
    tests = {
      pkg-config = testers.hasPkgConfigModules {
        package = finalAttrs.finalPackage;
      };
      # Upstream's test suite needs a running systemd
      nixos = nixosTests.exec0;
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
