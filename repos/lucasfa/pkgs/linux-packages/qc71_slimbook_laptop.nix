{
  lib,
  stdenv,
  fetchFromGitHub,
  kernel,
  kernelModuleMakeFlags,
  nix-update-script,
}:

stdenv.mkDerivation rec {
  pname = "qc71_slimbook_laptop";
  version = "1.3.3";

  src = fetchFromGitHub {
    owner = "Slimbook-Team";
    repo = "qc71_laptop";
    tag = version;
    hash = "sha256-kT0DushlZtDv016aWl1WA8gVe+uv08qWRIZeYkpdvAw=";
  };

  nativeBuildInputs = kernel.moduleBuildDependencies;

  makeFlags = kernelModuleMakeFlags ++ [
    "VERSION=${version}"
    "KDIR=${kernel.dev}/lib/modules/${kernel.modDirVersion}/build"
  ];

  installPhase = ''
    runHook preInstall
    make -C ${kernel.dev}/lib/modules/${kernel.modDirVersion}/build \
      M=$PWD modules_install INSTALL_MOD_PATH=$out INSTALL_MOD_DIR=extra DEPMOD=true \
      ''${makeFlags[@]}
    runHook postInstall
  '';

  # Upstream tags releases on the generic_slimbook branch
  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Linux driver for QC71 laptop, with Slimbook patches";
    homepage = "https://github.com/Slimbook-Team/qc71_laptop/";
    license = lib.licenses.gpl2Only;
    maintainers = with lib.maintainers; [ lucasfa ];
    platforms = lib.platforms.linux;
  };
}
