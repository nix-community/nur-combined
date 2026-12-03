{ mkCutefishDerivation, cutefish-toolkit }:

mkCutefishDerivation {
  pname = "cutefish-disk-utility";

  extraBuildInputs = [ cutefish-toolkit ];

  meta = {
    description = "Manage volumes, partitions, and disk images on Cutefish";
    mainProgram = "cutefish-disk-utility";
  };
}
