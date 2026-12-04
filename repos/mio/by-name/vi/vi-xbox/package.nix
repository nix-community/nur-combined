{
  fetchtorrent-high-peer-limit,
  fetchurlAria2,
  runCommand,
  coreutils,
}:
let
  data = fetchtorrent-high-peer-limit {
    url = "magnet:?xt=urn:btih:IZOWUDVMHAPGRSTXCFPUJ4M7BSLIXFMQ&dn=GTA6.Xbox.v1.0.2.1-CYBERLEEK&tr=udp%3A%2F%2Fopen.tracker.cl%3A1337%2Fannounce";
    hash = "sha256-fgW40p8I8t19G6Sr9MWPVp/Sf8TKUdKhwq8oJ6rM8aM=";
  };
  exe = fetchurlAria2 {
    url = "https://ia600506.us.archive.org/20/items/game_scarlett_master_202612/game_scarlett_master.exe";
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
