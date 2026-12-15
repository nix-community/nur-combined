{
  fetchFromGitHub,
  yt-dlp,
}:

yt-dlp.overrideAttrs (
  final: prev: {
    version = "2026.12.12-unstable-2026-12-14";

    src = fetchFromGitHub {
      owner = "yt-dlp";
      repo = "yt-dlp";
      rev = "484e9d210aa1133f5dd59c27276526089cdf71c2";
      hash = "sha256-/lzlGLBDq4KUjSM1Z+EOe2vM/EE2ZTtGwTbnS/wdYms=";
    };

    meta = prev.meta // {
      description = prev.meta.description + " (master branch)";
    };
  }
)
