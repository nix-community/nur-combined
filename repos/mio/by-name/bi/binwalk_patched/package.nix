{
  binwalk,
  python3Packages,
}:

let
  # nixpkgs' `uefi-firmware-parser` overrides `pname = "uefi-firmware-parser"`
  # on `toPythonApplication python3Packages.uefi-firmware`, which makes
  # `pythonMetadataCheckPhase` fail because the wheel's distribution metadata
  # is `uefi_firmware`. Use `toPythonApplication` directly without renaming
  # `pname` (it still provides `bin/uefi-firmware-parser`).
  uefi-firmware-parser' = python3Packages.toPythonApplication python3Packages.uefi-firmware;
in
binwalk.override {
  uefi-firmware-parser = uefi-firmware-parser';
}
