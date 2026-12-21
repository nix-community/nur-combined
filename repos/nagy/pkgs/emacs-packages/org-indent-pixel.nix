{
  lib,
  melpaBuild,
  fetchFromGitHub,
}:

melpaBuild {
  pname = "org-indent-pixel";
  version = "0.1.1";

  src = fetchFromGitHub {
    owner = "benthamite";
    repo = "org-indent-pixel";
    rev = "e1422d1e0b6401fadc86950c5721f69c75e6b560";
    hash = "sha256-K/pZshKLmmuQfBUeO03dpCGgMH1u10PDi/SZZVx/gEI=";
  };

  meta = {
    homepage = "https://github.com/benthamite/org-indent-pixel";
    description = "Pixel-accurate wrap-prefix for variable-pitch Org buffers";
    license = lib.licenses.gpl3Plus;
    maintainers = with lib.maintainers; [ nagy ];
  };
}
