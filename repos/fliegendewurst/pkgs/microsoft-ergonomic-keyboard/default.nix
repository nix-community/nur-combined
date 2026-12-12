{
  stdenv,
  lib,
  fetchFromGitLab,
  kernel,
  kernelModuleMakeFlags,
  kmod,
}:

let
  KDIR = "${kernel.dev}/lib/modules/${kernel.modDirVersion}";
in

stdenv.mkDerivation rec {
  name = "microsoft-ergonomic-keyboard-${version}-${kernel.version}";
  version = "1.0";

  src = fetchFromGitLab {
    owner = "arnekeller";
    repo = "microsoft-ergonomic-keyboard";
    rev = "f23be31228daa7ce62f019acb8f7a127e5bd846c";
    sha256 = "0knjkx4bqjxqsm2wly3dj96w1ljzhxavs26a3m65bb04phcb2n8w";
  };

  hardeningDisable = [
    "pic"
    "format"
  ];

  nativeBuildInputs = kernel.moduleBuildDependencies;
  buildInputs = [ kernel ];

  makeFlags = kernelModuleMakeFlags ++ [
    "KERNELRELEASE=${kernel.modDirVersion}"
    "KERNEL_DIR=${KDIR}/build"
    "INSTALL_MOD_PATH=${placeholder "out"}"
    "INSTALL_MOD_DIR=kernel/drivers/ergonomic-keyboard"
  ];

  installFlags = [
    "-C"
    "${KDIR}/build"
    "M=/build/source"
    "INSTALL_MOD_PATH=${placeholder "out"}"
    "INSTALL_MOD_DIR=kernel/drivers/ergonomic-keyboard"
  ];

  installTargets = [ "modules_install" ];

  meta = with lib; {
    description = "A kernel module to fix the office key on MS ergonomic keyboards";
    homepage = "https://gitlab.com/arnekeller/microsoft-ergonomic-keyboard";
    license = licenses.gpl2Only;
    maintainers = [ maintainers.fliegendewurst ];
    platforms = platforms.linux;
  };
}
