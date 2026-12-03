{
  lib,
  fetchFromGitHub,
  fetchPypi,
  nix-update-script,
  python3Packages,
  qt6,
  stdenv,
}:

let
  # Paramiko >= 4 removed the SHA-1 kex/host-key algorithms the vendored SSH
  # client in sc2.scng.reachssh needs for legacy network devices, so upstream
  # pins `paramiko>=3.4,<4`. nixpkgs only ships 5.x.
  paramiko = python3Packages.buildPythonPackage {
    pname = "paramiko";
    version = "3.5.1";
    format = "setuptools";

    src = fetchPypi {
      pname = "paramiko";
      version = "3.5.1";
      hash = "sha256-ssZlvEWyshW9fX8DmQGxSwZ9oA86EeZkCZX9WPJmSCI=";
    };

    dependencies = with python3Packages; [
      bcrypt
      cryptography
      pynacl
    ];

    build-system = [ python3Packages.setuptools ];

    pythonImportsCheck = [ "paramiko" ];

    # Upstream's suite spins up local SSH servers and is not needed here.
    doCheck = false;

    meta = {
      description = "Native Python SSHv2 protocol library";
      homepage = "https://github.com/paramiko/paramiko";
      license = lib.licenses.lgpl21Plus;
    };
  };
in
python3Packages.buildPythonApplication (finalAttrs: {
  pname = "seccart2";
  version = "2.0.0";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "scottpeterman";
    repo = "securecartography2";
    tag = "v${finalAttrs.version}";
    hash = "sha256-vBevrsj9jd4LTe51V4JJaJJ3imfZf96++Hm5Ouowky4=";
  };

  build-system = [ python3Packages.setuptools ];

  nativeBuildInputs = [ qt6.wrapQtAppsHook ];

  buildInputs = [ qt6.qtbase ] ++ lib.optionals stdenv.hostPlatform.isLinux [ qt6.qtwayland ];

  dependencies = with python3Packages; [
    aiofiles
    click
    cryptography
    netaddr
    openpyxl
    paramiko
    pysnmp
    pyqt6
    pyqt6-webengine
    pyyaml
    reportlab
    requests
    textfsm
    truststore
  ];

  # wrapQtAppsHook only wraps compiled binaries; make the generated Python
  # launchers pick up the Qt plugin paths as well.
  dontWrapQtApps = true;
  preFixup = ''
    # sc2.paths creates the user data directory at import time.
    export SECCART2_HOME=$TMPDIR/seccart2
    makeWrapperArgs+=("''${qtWrapperArgs[@]}")
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    "$out/bin/seccart2-discover" --help > /dev/null
    "$out/bin/seccart2-creds" --help > /dev/null
    "$out/bin/seccart2-audit" --help > /dev/null
    runHook postInstallCheck
  '';

  pythonImportsCheck = [
    "sc2"
    "sc2.scng.discovery"
    "sc2.ui"
    "sc2.ui.main_window"
  ];

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "SNMP/SSH network discovery and topology mapping GUI";
    homepage = "https://github.com/scottpeterman/securecartography2";
    changelog = "https://github.com/scottpeterman/securecartography2/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.gpl3Only;
    mainProgram = "seccart2";
    platforms = lib.platforms.linux;
  };
})
