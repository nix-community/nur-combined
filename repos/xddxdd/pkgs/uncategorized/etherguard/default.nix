{
  buildGoModule,
  fetchFromGitHub,
  lib,
  nix-update-script,
}:
buildGoModule (finalAttrs: {
  pname = "etherguard";
  version = "0.4.2";
  src = fetchFromGitHub {
    owner = "KusakabeShi";
    repo = "EtherGuard-VPN";
    tag = "v${finalAttrs.version}";
    hash = "sha256-yIi1iozbVbUirxFwKhirj4YrXRM4Iiz43GcYjRhcoPI=";
  };
  __structuredAttrs = true;
  strictDeps = true;
  vendorHash = "sha256-Yc+SSMfWr1Tt5Izl3k/G7Ruw2rhGUgJ35og7GzmN0as=";

  passthru.updateScript = nix-update-script { };
  meta = {
    changelog = "https://github.com/KusakabeShi/EtherGuard-VPN/releases/tag/v${finalAttrs.version}";
    mainProgram = "EtherGuard-VPN";
    maintainers = with lib.maintainers; [ xddxdd ];
    description = "Layer 2 version of WireGuard with Floyd Warshall implementation in Go";
    homepage = "https://github.com/KusakabeShi/EtherGuard-VPN";
    license = lib.licenses.mit;
    platforms = lib.platforms.linux;
  };
})
