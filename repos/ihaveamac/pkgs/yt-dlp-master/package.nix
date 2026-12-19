{
  fetchFromGitHub,
  yt-dlp,
}:

yt-dlp.overrideAttrs (
  final: prev: {
    version = "2026.12.12-unstable-2026-12-18";

    src = fetchFromGitHub {
      owner = "yt-dlp";
      repo = "yt-dlp";
      rev = "5069ada7332af7fa0f9ac3c770f402489621cbd7";
      hash = "sha256-+vjJ2H/P8i8brQAvkbMqhSmvv6LzqN/5kVfzG2Uukf8=";
    };

    meta = prev.meta // {
      description = prev.meta.description + " (master branch)";
    };
  }
)
