{ buildMozillaXpiAddon, fetchurl, lib, stdenv }:
  {
    "adguard-adblocker" = buildMozillaXpiAddon {
      pname = "adguard-adblocker";
      version = "5.5.4.55";
      addonId = "adguardadblocker@adguard.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5229923/adguard_adblocker-5.5.4.55.xpi";
      sha256 = "937dd8130b119dd8fcaa1bf486452880e63a69b57047ba448d13fa1d75064cee";
      meta = with lib;
      {
        homepage = "https://adguard.com/";
        description = "Unmatched adblock extension against advertising and pop-ups. Blocks ads on Facebook, Youtube and all other websites.";
        license = licenses.lgpl3;
        mozPermissions = [
          "tabs"
          "<all_urls>"
          "webRequest"
          "webRequestBlocking"
          "webNavigation"
          "storage"
          "contextMenus"
          "cookies"
          "privacy"
          "http://*/*"
          "https://*/*"
          "*://*.adguard.com/*/thankyou.html*"
          "*://*.adguard.info/*/thankyou.html*"
          "*://*.adguard.app/*/thankyou.html*"
          "*://reports.adguard.com/*"
          "*://reports.adguard.info/*"
          "*://reports.adguard.app/*"
        ];
        platforms = platforms.all;
      };
    };
    "calilay" = buildMozillaXpiAddon {
      pname = "calilay";
      version = "0.41.9";
      addonId = "{e2502f98-8bf2-11df-ade1-000c290539ce}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3731516/calilay-0.41.9.xpi";
      sha256 = "5bfbeb1f20276513ea8f92a74f4a53ebc078f9d6727d40b99b4f53b06f30a8bd";
      meta = with lib;
      {
        homepage = "http://sites.google.com/site/calilay/";
        description = "This can be used only in Japan.";
        license = licenses.bsd2;
        mozPermissions = [
          "tabs"
          "storage"
          "https://calil.jp/"
          "https://api.calil.jp/"
          "http://mediamarker.net/u/*"
          "http://www.amazon.co.jp/*"
          "https://www.amazon.co.jp/*"
          "https://bookmeter.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "kiseppe-price-chart-kindle" = buildMozillaXpiAddon {
      pname = "kiseppe-price-chart-kindle";
      version = "2.0.12";
      addonId = "kiseppe_ff@example.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5255248/kiseppe_price_chart_kindle-2.0.12.xpi";
      sha256 = "26afb2fa3b59a482f919ede200b12b319e382fcda76195077b31ae478189827b";
      meta = with lib;
      {
        homepage = "https://yapi.ta2o.net/kndlsl/kiseppe/";
        description = "キンドル書籍ページに価格推移グラフや割引情報を表示するブラウザ拡張機能\n\nDisplays price trends, discounts, and summary links for sales on Amazon Japan's Kindle pages. Only operates on www.amazon.co.jp.";
        license = licenses.mit;
        mozPermissions = [ "storage" "https://www.amazon.co.jp/*" ];
        platforms = platforms.all;
      };
    };
  }