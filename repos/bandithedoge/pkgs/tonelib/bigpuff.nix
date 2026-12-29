{ fetchurl, tonelib }:
tonelib.mkToneLib {
  pname = "bigpuff";
  version = "1.0.0";
  src = fetchurl {
    url = "https://tonelib.vip/download/26-10-23/ToneLib-BigPuff-amd64.deb";
    sha256 = "sha256-rZDJgfwVbc312kMtvna/1xwpOn5Hw1PGZsm+KNuDuUY=";
  };

  product = "Big Puff";
  id = "bpuff";

  meta = {
    description = "Fuzz Plugin of genuinely High Caliber";
    homepage = "https://tonelib.net/plugins/freeware/tl-big-puff";
    mainProgram = "ToneLib-BigPuff";
  };
}
