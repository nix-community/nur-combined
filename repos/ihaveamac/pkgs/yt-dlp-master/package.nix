{
  fetchFromGitHub,
  yt-dlp,
}:

yt-dlp.overrideAttrs (
  final: prev: {
    version = "2026.12.12-unstable-2026-12-22";

    src = fetchFromGitHub {
      owner = "yt-dlp";
      repo = "yt-dlp";
      rev = "525b8ebc637f3b8c85172755d6a606bd741b4080";
      hash = "sha256-hNnIQ5vJqG0yae9n0wHZsQqxk/+X9rCEq0GVtydjU70=";
    };

    meta = prev.meta // {
      description = prev.meta.description + " (master branch)";
    };
  }
)
