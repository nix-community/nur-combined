{
  fetchFromGitHub,
  yt-dlp,
}:

yt-dlp.overrideAttrs (
  final: prev: {
    version = "2026.11.23-unstable-2026-12-02";

    src = fetchFromGitHub {
      owner = "yt-dlp";
      repo = "yt-dlp";
      rev = "f1e037e988d331c9f8cef2c895d53cec542063df";
      hash = "sha256-3gAtIpXWpiYxymM3M53thpjr1XKOz5BRZnA+dsOBHWo=";
    };

    meta = prev.meta // {
      description = prev.meta.description + " (master branch)";
    };
  }
)
