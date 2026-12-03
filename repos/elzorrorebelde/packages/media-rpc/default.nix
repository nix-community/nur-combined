##########################################################################
#                                                                        #
#  This file is part of the elzorrorebelde/nur project                   #
#                                                                        #
#  Copyright (C) 2026 Jorge Javier Araya Navarro                         #
#                                                                        #
#  SPDX-License-Identifier: MIT                                          #
#                                                                        #
##########################################################################

{
  lib,
  fetchFromGitHub,
  python3,
  makeWrapper,
}:

let
  # Not packaged in nixpkgs; kept internal so it is always built against the
  # same interpreter as the application.
  discord-protos = python3.pkgs.callPackage ./discord-protos.nix { };

  pythonPath = python3.pkgs.makePythonPath dependencies;

  dependencies =
    with python3.pkgs;
    [
      python-dotenv
      requests
      pysocks
      protobuf
      pypresence
      websocket-client
    ]
    ++ [ discord-protos ];
in
python3.pkgs.buildPythonApplication {
  pname = "media-rpc";
  version = "unstable-2026-11-11";
  format = "other";

  src = fetchFromGitHub {
    owner = "MakD";
    repo = "media-rpc";
    rev = "e6aa55834f2f6d9d4fe9cb572b580f5e7eb2f46a";
    hash = "sha256-qf+Z2yHgHk7VmBfZEoREhcHgqZL73dS5uprqhDtnUS4=";
  };

  # Upstream has no packaging metadata: no setup.py, no pyproject.toml.
  inherit dependencies;

  # Navidrome hands out /share/img/<jwt> links signed with the host it was
  # queried with; when that host is only reachable on the LAN, Discord (which
  # downloads the artwork itself) shows a placeholder. The patch falls back to
  # Deezer's public cover URLs in that case and keeps using Navidrome's own
  # links when they are publicly reachable.
  patches = [ ./navidrome-public-covers.patch ];

  nativeBuildInputs = [ makeWrapper ];

  dontBuild = true;
  doCheck = false;

  # Use XDG paths instead of the script directory / current working directory,
  # so the package behaves the same when run by hand or as a service.
  postPatch = ''
    substituteInPlace media_rpc.py \
      --replace-fail 'env_path = os.path.join(os.path.dirname(os.path.abspath(__file__)), ".env")' \
                     'config_home = os.environ.get("XDG_CONFIG_HOME") or os.path.join(os.path.expanduser("~"), ".config")
    env_path = os.path.join(config_home, "media-rpc", "env")
    if not os.path.isfile(env_path):
        print(f"warning: configuration file not found: {env_path}")'

    substituteInPlace cache_handler.py \
      --replace-fail 'COVER_CACHE_FILE = "cover_cache.json"' \
                     'CACHE_DIR = os.path.join(os.environ.get("XDG_CACHE_HOME") or os.path.join(os.path.expanduser("~"), ".cache"), "media-rpc")
    os.makedirs(CACHE_DIR, exist_ok=True)
    COVER_CACHE_FILE = os.path.join(CACHE_DIR, "cover_cache.json")' \
      --replace-fail 'POSTER_CACHE_FILE = "poster_cache.json"' \
                     'POSTER_CACHE_FILE = os.path.join(CACHE_DIR, "poster_cache.json")' \
      --replace-fail 'LIBRARY_CACHE_FILE = "library_cache.json"' \
                     'LIBRARY_CACHE_FILE = os.path.join(CACHE_DIR, "library_cache.json")'
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p $out/share/media-rpc $out/bin
    cp cache_handler.py media_rpc.py $out/share/media-rpc/
    cp -r discord_connection media_server_connection $out/share/media-rpc/

    makeWrapper ${python3.interpreter} $out/bin/media-rpc \
      --add-flags $out/share/media-rpc/media_rpc.py \
      --prefix PYTHONPATH : "${pythonPath}"

    runHook postInstall
  '';

  meta = {
    description = "Discord Rich Presence client for Jellyfin, Audiobookshelf and Navidrome";
    longDescription = ''
      media-rpc polls your Jellyfin, Audiobookshelf or Navidrome instance and
      publishes what is currently playing as Discord Rich Presence, including
      cover art, timestamps and links. It talks to Discord either through the
      local RPC socket or through the gateway.

      The main script lives in $out/share/media-rpc. Configuration is read from
      $XDG_CONFIG_HOME/media-rpc/env (a dotenv file) and caches are stored in
      $XDG_CACHE_HOME/media-rpc.
    '';
    homepage = "https://github.com/MakD/media-rpc";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ elzorrorebelde ];
    platforms = lib.platforms.unix;
    mainProgram = "media-rpc";
  };
}
