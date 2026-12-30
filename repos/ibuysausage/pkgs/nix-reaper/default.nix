{
  lib,
  stdenv,
  fetchFromGitHub,
}:
stdenv.mkDerivation rec {
  pname = "nix-reaper";
  version = "c8d1864";
  src = fetchFromGitHub {
    owner = "ibuysausage";
    repo = "nix-reaper";
    rev = version;
    sha256 = "sha256-7OkChgwatBV/cSzRnNXmWNi4kTEw9OiqL83kih4KYLQ=";
  };
  buildPhase = ''
    $CC -O2 -Wall -o nix-reaper nix-reaper.c
  '';
  installPhase = ''
    install -Dm755 nix-reaper $out/bin/nix-reaper
  '';
  meta = with lib; {
    description = "Clean old Nix generations, garbage, caches and more";
    homepage = "https://github.com/ibuysausage/nix-reaper";
    license = licenses.mit;
    platforms = platforms.linux;
    mainProgram = "nix-reaper";
  };
}
