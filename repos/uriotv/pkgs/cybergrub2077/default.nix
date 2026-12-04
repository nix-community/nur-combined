{
  lib,
  stdenv,
  fetchFromGitHub,
  logoName ? "samurai",
}:

stdenv.mkDerivation {
  pname = "cyber-grub-2077";
  version = "3.0.0-unstable-2026-12-03";

  src = fetchFromGitHub {
    owner = "adnksharp";
    repo = "CyberGRUB-2077";
    rev = "b07dd6a2dbdf93173901be424927434b79b96e2f";
    sha256 = "sha256-yp6Fflv1kcRcWZ8OrN4gM72f2Tsm569qmLyJs5UPHMk=";
  };

  # Faza instalacji odwzorowująca logikę skryptu install.sh
  installPhase = ''
    mkdir -p $out

    # 1. Kopiujemy pliki motywu z podkatalogu do głównego katalogu wyjściowego (spłaszczamy strukturę)
    cp -r CyberGRUB-2077/* $out/

    # 2. Wybieramy logo z folderu img/logos i zapisujemy jako logo.png
    # Dostępne loga w repo to m.in.: samurai, bios, cyberpunk, glitch...
    if [ -f "img/logos/${logoName}.png" ]; then
      cp "img/logos/${logoName}.png" $out/logo.png
    else
      echo "Ostrzeżenie: Logo '${logoName}' nie istnieje, używam domyślnego 'samurai'."
      cp "img/logos/samurai.png" $out/logo.png
    fi
  '';

  meta = with lib; {
    description = "Cyberpunk 2077 inspired GRUB theme";
    homepage = "https://github.com/adnksharp/CyberGRUB-2077";
    license = licenses.unlicense;
    platforms = platforms.linux;
  };
}
