{
  fetchFromGitHub,
  yt-dlp,
}:

yt-dlp.overrideAttrs (
  final: prev: {
    version = "2026.12.12-unstable-2026-12-26";

    src = fetchFromGitHub {
      owner = "yt-dlp";
      repo = "yt-dlp";
      rev = "526601c4a3910b18638c9def33cb677dfa901317";
      hash = "sha256-PfiH6UaueUOCI6ZCQKmF8QHe3/I60BYiPHFjVqGWS5s=";
    };

    meta = prev.meta // {
      description = prev.meta.description + " (master branch)";
    };
  }
)
