{
  lib,
  rustPlatform,
  fetchFromGitHub,
  makeWrapper,
  util-linux,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "dfcore";
  version = "0.2.1";

  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "tylerstyle";
    repo = "dfcore";
    tag = "v${finalAttrs.version}";
    hash = "sha256-/z5B1YFEWZoECWThasMnEvraIFZhoGr01+rGuuzLRPA=";
  };

  cargoHash = "sha256-VJ4GnJ9EUxcC35nK0qn45fx7b2th7p8aeLDQUTKT/iA=";

  nativeBuildInputs = [ makeWrapper ];

  postInstall = ''
    # dfcore-protect reads the device tree with lsblk
    wrapProgram $out/bin/dfcore-protect \
      --prefix PATH : ${lib.makeBinPath [ util-linux ]}
  '';

  meta = {
    description = "Shared forensic safety core for dfnix tools (device topology, protected-device registry, audit log)";
    homepage = "https://github.com/tylerstyle/dfcore";
    changelog = "https://github.com/tylerstyle/dfcore/releases/tag/${finalAttrs.src.tag}";
    license = with lib.licenses; [ mit asl20 ];
    maintainers = with lib.maintainers; [ ] ++ lib.optionals (lib.maintainers ? tylerstyle) [ lib.maintainers.tylerstyle ];
    mainProgram = "dfcore-audit";
    platforms = lib.platforms.linux;
  };
})
