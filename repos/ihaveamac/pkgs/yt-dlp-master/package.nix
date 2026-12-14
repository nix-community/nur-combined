{
  fetchFromGitHub,
  yt-dlp,
}:

yt-dlp.overrideAttrs (
  final: prev: {
    version = "2026.12.12-unstable-2026-12-13";

    src = fetchFromGitHub {
      owner = "yt-dlp";
      repo = "yt-dlp";
      rev = "66f1f42f88c01399e4e80b415210c89b40ecd2a3";
      hash = "sha256-DI5tn6VjWBetVAEZh02IvBqFQKcZaxl2OfxYPaST1b0=";
    };

    meta = prev.meta // {
      description = prev.meta.description + " (master branch)";
    };
  }
)
