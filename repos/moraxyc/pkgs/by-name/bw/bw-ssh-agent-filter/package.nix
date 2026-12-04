{
  lib,
  buildGoModule,
  openssh,
  polkit,
  stdenv,
  writableTmpDirAsHomeHook,
  versionCheckHook,
}:
buildGoModule (finalAttrs: {
  pname = "bw-ssh-agent-filter";
  version = "1.2.1";

  src = ./.;

  vendorHash = "sha256-I3/a72MNgWYZ574o3GvNjCHZaKVwD3o9DK8jb485UYY=";

  ldflags = [
    "-s"
    "-X main.version=${finalAttrs.version}"
    "-X main.sshAgentPath=${lib.getExe' openssh "ssh-agent"}"
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [
    "-X main.pkcheckPath=${lib.getExe' polkit "pkcheck"}"
  ];

  nativeBuildInputs = [ writableTmpDirAsHomeHook ];

  # touchid-go builds with -fmodules; clang's default module cache lives in the
  # Darwin user cache dir under /var/folders, which the sandbox cannot write.
  preBuild = lib.optionalString stdenv.hostPlatform.isDarwin ''
    export CGO_CFLAGS="''${CGO_CFLAGS:--O2 -g} -fmodules-cache-path=$TMPDIR/clang-module-cache -Wno-unused-command-line-argument"
  '';

  postInstall = ''
    install -Dm444 com.moraxyc.bw-ssh-agent-filter.policy -t $out/share/polkit-1/actions
  '';

  doInstallCheck = true;
  nativeCheckInputs = [
    openssh
    versionCheckHook
  ];
  versionCheckProgramArg = "-version";

  passthru.updateScript = ./update.sh;

  meta = {
    description = "SSH agent proxy for filtering and reordering Bitwarden SSH keys";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ moraxyc ];
    mainProgram = "bw-ssh-agent-filter";
  };
})
