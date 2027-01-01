/**
  Tailnet (enkelm/pi-roam-tailnet, MIT): a Pi Roam plugin with its own tailnet
  node, which lists tailnet machines and forwards ports over the tailnet.

  Put $out/share/pi-roam/plugins/pi-roam-tailnet in ~/.config/pi/plugins/.
  The plugin is TypeScript source that Roam builds; its Go program is built here
  and sits in its bin/, where the plugin looks before downloading a release.
*/
{
  lib,
  buildGoModule,
  fetchFromGitHub,
}:
buildGoModule (finalAttrs: {
  pname = "pi-roam-tailnet";
  version = "0.1.1";

  src = fetchFromGitHub {
    owner = "enkelm";
    repo = "pi-roam-tailnet";
    tag = "v${finalAttrs.version}";
    hash = "sha256-GdUPFBHCjPojVe3p2nSRp6npPaU4szSsIaAD+OJAbaU=";
  };
  vendorHash = "sha256-OP/G7a6WB/HlklG3zhOnZuZVN2WiakpqsodTc3X/8U8=";

  subPackages = ["cmd/pi-tailnet"];

  # Upstream turns on sign-in by Tailscale identity, which makes every untagged
  # device of the node's owner an owner of the Pi. Ship it off; Global → Tailnet
  # turns it on. The embedded node also uploads its logs to Tailscale; opt out.
  postPatch = ''
    substituteInPlace src/server/store.ts src/server.ts \
      --replace-fail "ssoEnabled: true" "ssoEnabled: false"
    substituteInPlace cmd/pi-tailnet/main.go \
      --replace-fail 'func main() {' 'func main() { envknob.SetNoLogsNoSupport()' \
      --replace-fail '"tailscale.com/ipn"' '"tailscale.com/envknob"; "tailscale.com/ipn"'
  '';

  # subPackages limits what is installed; test every package.
  checkPhase = ''
    runHook preCheck
    go test ./...
    runHook postCheck
  '';

  postInstall = ''
    plugin=$out/share/pi-roam/plugins/pi-roam-tailnet
    mkdir -p $plugin/bin
    cp -r src plugin.json package.json README.md CHANGELOG.md LICENSE $plugin/
    mv $out/bin/pi-tailnet $plugin/bin/
    rmdir $out/bin
  '';

  meta = {
    description = "Pi Roam plugin: tailnet machines and port forwards through an embedded Tailscale node";
    homepage = "https://github.com/enkelm/pi-roam-tailnet";
    changelog = "https://github.com/enkelm/pi-roam-tailnet/blob/v${finalAttrs.version}/CHANGELOG.md";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [akshatagarwl];
    platforms = ["aarch64-darwin" "x86_64-darwin" "aarch64-linux" "x86_64-linux"];
  };
})
