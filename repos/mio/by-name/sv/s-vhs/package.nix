{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  tmux,
  asciinema,
}:

stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "s-vhs";
  version = "0.7.2";

  src = fetchFromGitHub {
    owner = "dimk90";
    repo = "s-vhs";
    tag = "v${finalAttrs.version}";
    hash = "sha256-+a6kYNEzBdPUyarZ8S9Kt/7Vja4r8m0NK/ZuQYO7GkQ=";
  };

  dontBuild = true;

  installPhase = ''
    runHook preInstall

    install -Dm644 s-vhs.sh "$out/share/s-vhs/s-vhs.sh"
    mkdir -p "$out/bin"
    cat > "$out/bin/s-vhs.sh" <<EOF
    #!${stdenvNoCC.shell}
    export PATH="${
      lib.makeBinPath [
        tmux
        asciinema
      ]
    }:$PATH"
    exec ${stdenvNoCC.shell} "$out/share/s-vhs/s-vhs.sh" "\$@"
    EOF
    chmod +x "$out/bin/s-vhs.sh"

    runHook postInstall
  '';

  meta = {
    description = "Scriptable terminal recorder using tmux and asciinema";
    homepage = "https://github.com/dimk90/s-vhs";
    license = lib.licenses.mit;
    mainProgram = "s-vhs.sh";
    platforms = lib.platforms.unix;
  };
})
