/**
  Session sync (alessandrojcm/pi-session-sync, MIT): a Pi Roam plugin that keeps
  the sessions of two Pis the same, and its relay, here on workerd rather than
  Cloudflare.

  Put $out/share/pi-roam/plugins/pi-session-sync in ~/.config/pi/plugins/ on both
  Pis, which must run the same Pi Roam. Run the relay with

    TOKEN=... pi-session-sync-relay --socket-addr=http=127.0.0.1:8798 --directory-path=data=/var/lib/relay

  It reads Pi Roam's own tables: before bumping either, run its `npm test` with
  STREAMS set to this relay.
*/
{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  makeWrapper,
  callPackage,
  curl,
  workerd ? callPackage ../workerd {inherit lib;},
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "pi-session-sync";
  version = "0.7.2";

  # Upstream has no tags; this is the commit named 0.7.2.
  src = fetchFromGitHub {
    owner = "alessandrojcm";
    repo = "pi-session-sync";
    rev = "160df2fe65391873619cce1f66a0ce99a49f4bb2";
    hash = "sha256-8HYz1vcGqz1LiGiKpWMxyRPYDAwqLRc6ekEx5N05Qog=";
  };

  nativeBuildInputs = [makeWrapper];

  installPhase = ''
    runHook preInstall
    plugin=$out/share/pi-roam/plugins/pi-session-sync
    relay=$out/share/pi-session-sync-relay
    mkdir -p $plugin $relay
    cp service/worker.js $relay/
    cp ${./relay.capnp} $relay/relay.capnp
    # Everything but the tests and the relay: a list of files here would miss new ones.
    rm -r service test oxlint.config.ts
    cp -r . $plugin/
    makeWrapper ${lib.getExe workerd} $out/bin/pi-session-sync-relay \
      --add-flags "serve $relay/relay.capnp"
    runHook postInstall
  '';

  # A token is needed, and what was written is there after a restart.
  doInstallCheck = true;
  nativeInstallCheckInputs = [curl];
  __darwinAllowLocalNetworking = true;
  installCheckPhase = ''
    runHook preInstallCheck
    mkdir data
    url=http://127.0.0.1:18798/a/b
    start() {
      TOKEN=check $out/bin/pi-session-sync-relay --socket-addr=http=127.0.0.1:18798 --directory-path=data=$PWD/data &
      relay=$!
      curl -s -o /dev/null --retry 20 --retry-connrefused --retry-delay 1 $url
    }
    ask() { curl -sf -H 'Authorization: Bearer check' -H 'Content-Type: application/json' "$@"; }
    start
    [ "$(curl -s -o /dev/null -w '%{http_code}' $url)" = 401 ]
    ask -X PUT $url
    ask -X POST -d '[{"kept":1}]' $url
    kill $relay; wait $relay || true
    start
    ask "$url?offset=-1" | grep -F '{"kept":1}'
    kill $relay; wait $relay || true
    runHook postInstallCheck
  '';

  meta = {
    description = "Pi Roam plugin that keeps the sessions of two Pis the same, with its relay";
    homepage = "https://github.com/alessandrojcm/pi-session-sync";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [akshatagarwl];
    mainProgram = "pi-session-sync-relay";
    inherit (workerd.meta) platforms;
  };
})
