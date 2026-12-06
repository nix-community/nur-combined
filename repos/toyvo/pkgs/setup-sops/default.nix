{
  writeShellScriptBin,
  stdenv,
  age,
  lib,
  ...
}:
writeShellScriptBin "setup-sops" ''
  destination="$HOME/${
    if stdenv.hostPlatform.isDarwin then "Library/Application Support" else ".config"
  }/sops/age"
  mkdir -p "$destination"
  echo "$(${age}/bin/age-keygen -pq)" > "$destination/keys.txt"
  sudo mkdir -p /var/sops/age
  sudo cp "$destination/keys.txt" /var/sops/age/keys.txt
''
// {
  meta = {
    description = "Create an age key and place it in the default sops location for editing";
    homepage = "https://github.com/ToyVoDev/nixcfg";
    license = lib.licenses.mit;
    mainProgram = "setup-sops";
    platforms = lib.platforms.unix;
    maintainers = with lib.maintainers; [ toyvo ];
  };
}
