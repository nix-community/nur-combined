{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
}:

stdenvNoCC.mkDerivation {
  pname = "ast-grep-skills";
  version = "0-unstable-2026-12-10";

  src = fetchFromGitHub {
    owner = "ast-grep";
    repo = "agent-skill";
    rev = "eeaf83b410a230308f611dccdb8c701c1c667e20";
    hash = "sha256-ShhAUE04pn/Rj1L2B0z31fg6cO7V3vAzrYV8ub90QU4=";
  };

  dontBuild = true;

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/share/agent-skills"
    for dir in ast-grep/skills/*; do
      if [ -d "$dir" ] && [ -f "$dir/SKILL.md" ]; then
        cp -r "$dir" "$out/share/agent-skills/$(basename "$dir")"
      fi
    done
    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    found=0
    for dir in "$out/share/agent-skills"/*; do
      [ -d "$dir" ] || continue
      test -f "$dir/SKILL.md"
      found=$((found + 1))
    done
    test "$found" -gt 0
    runHook postInstallCheck
  '';

  passthru.nixUpdateArgs = [ "--version=branch" ];

  meta = {
    description = "Agent skills for ast-grep";
    homepage = "https://github.com/ast-grep/agent-skill";
    license = lib.licenses.unfree;
    platforms = lib.platforms.all;
  };
}
