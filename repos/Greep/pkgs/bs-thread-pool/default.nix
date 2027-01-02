{
  lib,
  stdenv,
  fetchFromGitHub,
  maintainers,
}:

let
  version = "6.0.0";
in

stdenv.mkDerivation {
  pname = "bs-thread-pool";
  inherit version;

  src = fetchFromGitHub {
    owner = "bshoshany";
    repo = "thread-pool";
    tag = "v${version}";
    sha256 = "sha256-9MY8qGw/N69F9JFA7TIjLrFNlQnCgdasugH/3BzL1bg=";
  };

  dontBuild = true;
  dontConfigure = true;

  installPhase = ''
    runHook preInstall

    install -Dm644 include/BS_thread_pool.hpp -t $out/include

    runHook postInstall
  '';

  meta = with lib; {
    description = "Fast, lightweight, modern, and easy-to-use C++17 / C++20 / C++23 thread pool library";
    homepage = "https://github.com/bshoshany/thread-pool";
    downloadPage = "https://github.com/bshoshany/thread-pool";
    sourceProvenance = with sourceTypes; [ fromSource ];
    license = licenses.mit;
    platforms = platforms.all;
    changelog = "https://github.com/bshoshany/thread-pool/blob/master/CHANGELOG.md";
    maintainers = with maintainers; [ bensuperpc ];
  };
}