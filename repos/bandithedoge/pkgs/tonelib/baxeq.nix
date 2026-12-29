{ fetchurl, tonelib }:
tonelib.mkToneLib {
  pname = "baxeq";
  version = "1.0.0";
  src = fetchurl {
    url = "https://tonelib.vip/download/25-04-18/ToneLib-BaxEq-amd64.deb";
    sha256 = "sha256-jettgJCOX3Em/+BVWfIEF8UYl1Ele3cBD1Ci+Hsx3FY=";
  };

  product = "BaxEQ";
  id = "bax";

  meta = {
    description = "Fuzz Plugin of genuinely High Caliber";
    homepage = "https://tonelib.net/plugins/freeware/tl-big-puff";
    mainProgram = "ToneLib-BigPuff";
  };
}
