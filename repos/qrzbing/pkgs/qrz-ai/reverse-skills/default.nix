{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
}:

stdenvNoCC.mkDerivation {
  pname = "reverse-skills";
  version = "0-unstable-2026-05-06";

  src = fetchFromGitHub {
    owner = "P4nda0s";
    repo = "reverse-skills";
    rev = "a2baa31c58a3567977188414da68c8c842057152";
    hash = "sha256-BXS/V5dw/aMJaM0+c9j/VNq0BzTWT8YGI4Qw+V/VlKI=";
  };

  dontBuild = true;
  # Skill payload includes Android device binaries (e.g. panda-dex-dumper) that
  # must retain their upstream bytes unmodified.
  dontStrip = true;
  dontPatchELF = true;

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/share/agent-skills"
    for dir in skills/*; do
      [ -d "$dir" ] || continue
      if [ -f "$dir/SKILL.md" ] || [ -f "$dir/skill.md" ]; then
        dest="$out/share/agent-skills/$(basename "$dir")"
        cp -r "$dir" "$dest"
        # Normalize lowercase skill.md (e.g. rev-ios-dump) to SKILL.md.
        if [ ! -f "$dest/SKILL.md" ] && [ -f "$dest/skill.md" ]; then
          mv "$dest/skill.md" "$dest/SKILL.md"
        fi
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
    description = "Reverse engineering agent skills collection";
    homepage = "https://github.com/P4nda0s/reverse-skills";
    license = lib.licenses.unfree;
    platforms = lib.platforms.all;
  };
}
