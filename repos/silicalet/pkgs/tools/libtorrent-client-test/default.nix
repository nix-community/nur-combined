{
  stdenv,
  cmake,
  boost,
  libtorrent-rasterbar,
  openssl,
}:

stdenv.mkDerivation {
  pname = "libtorrent-client-test";
  inherit (libtorrent-rasterbar) version src;

  strictDeps = true;
  nativeBuildInputs = [ cmake ];
  buildInputs = [
    boost
    libtorrent-rasterbar
    openssl
  ];

  # Upstream's examples expect an in-tree library target. Use the matching
  # Nixpkgs library instead, without rebuilding it or the other examples.
  dontUnpack = true;
  preConfigure = ''
    cat > CMakeLists.txt <<EOF
    cmake_minimum_required(VERSION 3.20...3.30)
    project(libtorrent-client-test)
    find_package(LibtorrentRasterbar CONFIG REQUIRED)
    add_library(torrent-rasterbar ALIAS LibtorrentRasterbar::torrent-rasterbar)
    add_subdirectory("$src/examples" examples EXCLUDE_FROM_ALL)
    # The piece matrix uses append_utf8_codepoint, private to the shared library.
    target_sources(client_test PRIVATE "$src/src/utf8.cpp")
    install(TARGETS client_test RUNTIME DESTINATION bin)
    install(FILES "$src/LICENSE" DESTINATION share/licenses/$pname)
    EOF
  '';
  buildFlags = [ "client_test" ];

  doInstallCheck = stdenv.buildPlatform.canExecute stdenv.hostPlatform;
  installCheckPhase = ''
    runHook preInstallCheck
    "$out/bin/client_test" --alert_mask=error,dht,dht_log,dht_operation,tracker,torrent_log,session_log \
      --list-settings > settings
    grep -q '^listen_interfaces=' settings
    grep -q '^dht_bootstrap_nodes=' settings
    runHook postInstallCheck
  '';

  meta = {
    description = "Terminal BitTorrent client for debugging libtorrent sessions, DHT and trackers";
    homepage = "https://libtorrent.org/client_test.html";
    inherit (libtorrent-rasterbar.meta) changelog license platforms;
    mainProgram = "client_test";
  };
}
