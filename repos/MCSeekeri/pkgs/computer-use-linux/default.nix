{
  lib,
  fetchFromGitHub,
  rustPlatform,
  makeWrapper,
  nix-update-script,
  glib,
  gsettings-desktop-schemas,
  dconf,
  systemd,
  procps,
  wtype,
  xdotool,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "computer-use-linux";
  version = "0.7.68";

  src = fetchFromGitHub {
    owner = "agent-sh";
    repo = "computer-use-linux";
    tag = "v${finalAttrs.version}";
    hash = "sha256-5jc1IKmGtpB+fTjuqKekRTtx1vAn7QjLw0hsokRsR3k=";
  };

  cargoHash = "sha256-L2A2ht0MidRCuadFJpOZwcZ6Hd/YennhkJE/Aao4rfw=";

  nativeBuildInputs = [ makeWrapper ];

  postInstall = ''
    wrapProgram $out/bin/computer-use-linux \
      --prefix PATH : ${
        lib.makeBinPath [
          glib
          procps
          systemd
          wtype
          xdotool
        ]
      } \
      --prefix XDG_DATA_DIRS : "${gsettings-desktop-schemas}/share/gsettings-schemas/${gsettings-desktop-schemas.name}" \
      --prefix GIO_EXTRA_MODULES : "${lib.getLib dconf}/lib/gio/modules"
  '';

  doCheck = false;

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Native Linux desktop control for AI agents over MCP, Pi and CLI";
    homepage = "https://github.com/agent-sh/computer-use-linux";
    changelog = "https://github.com/agent-sh/computer-use-linux/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.mit;
    mainProgram = "computer-use-linux";
    platforms = lib.platforms.linux;
    sourceProvenance = with lib.sourceTypes; [ fromSource ];
    maintainers = with lib.maintainers; [ MCSeekeri ];
  };
})
