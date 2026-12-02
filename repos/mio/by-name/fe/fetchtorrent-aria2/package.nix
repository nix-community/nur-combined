{
  lib,
  runCommand,
  aria2,
  cacert,
}:
{
  url,
  name ?
    if (builtins.match ".*xt=urn:bt[im]h:([^&]{64}|[^&]{40}).*" url) == null then
      "bittorrent"
    else
      "bittorrent-" + builtins.head (builtins.match ".*xt=urn:bt[im]h:([^&]{64}|[^&]{40}).*" url),
  hash,
  recursiveHash ? true,
  flatten ? true,
  postFetch ? "",
  postUnpack ? "",
  meta ? { },
}:
runCommand name
  {
    inherit meta;
    nativeBuildInputs = [
      aria2
      cacert
    ];
    outputHashAlgo = if hash != "" then null else "sha256";
    outputHash = hash;
    outputHashMode = if recursiveHash then "recursive" else "flat";
    inherit url;
  }
  ''
    export HOME="$TMP"
    mkdir -p "$out"
    ${
      if flatten then
        ''downloadedDirectory="$(mktemp -d "$out/downloadedDirectory.XXXXXXXXXX")"''
      else
        ''downloadedDirectory="$out"''
    }

    aria2 --seed-time=0 --dir="$downloadedDirectory" "$url"

    ${postUnpack}

    ${lib.optionalString flatten ''
      shopt -s dotglob nullglob
      downloadedFiles=("$downloadedDirectory"/*)
      if [[ ''${#downloadedFiles[@]} -eq 0 ]]; then
        echo "Failed to download any files." >&2
        exit 1
      elif [[ ''${#downloadedFiles[@]} -eq 1 && -d "''${downloadedFiles[0]}" ]]; then
        mv -v "''${downloadedFiles[0]}"/* "$out"
      else
        mv -v "''${downloadedFiles[@]}" "$out"
      fi
      rm -rf "$downloadedDirectory"
    ''}

    ${postFetch}
  ''
