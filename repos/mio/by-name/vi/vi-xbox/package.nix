{
  fetchtorrent-high-peer-limit,
  fetchurlAria2,
  runCommand,
  coreutils,
}:
let
  data = fetchtorrent-high-peer-limit {
    url = "magnet:?xt=urn:btih:IZOWUDVMHAPGRSTXCFPUJ4M7BSLIXFMQ";
    hash = "sha256-fgW40p8I8t19G6Sr9MWPVp/Sf8TKUdKhwq8oJ6rM8aM=";
  };
  exe = fetchurlAria2 {
    url = "https://ia601401.us.archive.org/27/items/game_scarlett_master_20261123/game_scarlett_master.exe";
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
