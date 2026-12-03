{ fetchtorrent }:
{
  backend ? "transmission",
  config ? { },
  ...
}@args:
assert backend == "transmission";
fetchtorrent (
  args
  // {
    inherit backend;
    config = {
      # Transmission defaults to 200 peers globally and 50 per torrent.
      "peer-limit-global" = 1000;
      "peer-limit-per-torrent" = 500;
    }
    // config;
  }
)
