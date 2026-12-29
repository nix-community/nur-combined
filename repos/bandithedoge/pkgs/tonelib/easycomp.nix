{ fetchurl, tonelib }:
tonelib.mkToneLib {
  pname = "easycomp";
  version = "2.2.1";
  src = fetchurl {
    url = "https://tonelib.vip/download/24-10-05/ToneLib-EasyComp-amd64.deb";
    sha256 = "sha256-0ux+COXnLCk68eTEnNaCmvyuy4HJj4ggdXBpVLsguTQ=";
  };

  product = "EasyComp";
  id = "ecmp";

  meta = {
    description = "Powerful Compressor without any Complexity";
    homepage = "https://tonelib.net/plugins/tl-easycomp.html";
    mainProgram = "ToneLib-EasyComp";
  };
}
