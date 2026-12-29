{
  requireFileT,
  fetchurlAria2,
  runCommand,
  coreutils,
}:
let
  data = requireFileT {
    id = "IZOWUDVMHAPGRSTXCFPUJ4M7BSLIXFMQ";
    hash = "sha256-fgW40p8I8t19G6Sr9MWPVp/Sf8TKUdKhwq8oJ6rM8aM=";
  };
  exe = fetchurlAria2 {
    url = "https://dn721902.ca.archive.org/0/items/game_scarlett_master_research/game_scarlett_master.exe";
    hash = "sha256-6VAgsvpKch2z31n97PdWIXMKxVnYg1JS9sO2WNWgiZM=";
  };
in
runCommand "vi-xbox"
  {
    nativeBuildInputs = [ coreutils ];
    src = data;
    passthru = {
      inherit data exe;
    };
  }
  ''
    mkdir $out
    ln -s ${data}/* $out/
    ln -s ${exe} $out/game_scarlett_master.exe
  ''
