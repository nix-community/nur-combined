{ requireFile, torrentFetcher }:
{
  url,
  hash,
  name ? "requireFileT",
  message ? null,
  ...
}@args:
if hash == "" then
  torrentFetcher {
    inherit url;
    hash = "";
  }
else
  requireFile {
    inherit name;
    hash = hash;
    url = url;
    message =
      if message != null then
        message
      else
        ''
          This package requires a large file that cannot be fetched automatically.
          Please download it (magnet: ${url}) and add it to the Nix store:

            nix-store --add-fixed sha256 <file>

          Or override the package's requireFileT argument to fetch it automatically.
        '';
  }
