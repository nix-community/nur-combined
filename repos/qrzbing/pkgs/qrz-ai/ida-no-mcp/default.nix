{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
}:

stdenvNoCC.mkDerivation {
  pname = "ida-no-mcp";
  version = "0-unstable-2026-07-26";

  src = fetchFromGitHub {
    owner = "P4nda0s";
    repo = "IDA-NO-MCP";
    rev = "2a48a91da706eb778761bfd47e5bb9dde8b651fb";
    hash = "sha256-DBd2OPhficOl8JsCOgIOfrHE/mgDOR/Fw4PwaJHKd0c=";
  };

  dontBuild = true;

  installPhase = ''
    runHook preInstall
    plugin=""
    if [ -f oldpython/INP.py ]; then
      plugin="oldpython/INP.py"
    elif [ -f INP.py ]; then
      plugin="INP.py"
    else
      echo "Could not find INP.py in IDA-NO-MCP source" >&2
      exit 1
    fi

    install -Dm644 "$plugin" "$out/share/ida-plugins/INP.py"

    skillDir="$out/share/agent-skills/IDA-NO-MCP"
    mkdir -p "$skillDir"
    install -Dm644 "$plugin" "$skillDir/INP.py"
    for doc in README.md README_EN.md; do
      if [ -f "$doc" ]; then
        install -Dm644 "$doc" "$skillDir/$doc"
      fi
    done
    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    test -f "$out/share/ida-plugins/INP.py"
    test -f "$out/share/agent-skills/IDA-NO-MCP/INP.py"
    test -f "$out/share/agent-skills/IDA-NO-MCP/README.md"
    runHook postInstallCheck
  '';

  passthru.nixUpdateArgs = [ "--version=branch" ];

  meta = {
    description = "IDA Pro export plugin and AI reverse-engineering instructions without MCP";
    homepage = "https://github.com/P4nda0s/IDA-NO-MCP";
    license = lib.licenses.unfree;
    platforms = lib.platforms.all;
  };
}
