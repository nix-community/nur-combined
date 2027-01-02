{ buildMozillaXpiAddon, fetchurl, lib, stdenv }:
  {
    "10ten-ja-reader" = buildMozillaXpiAddon {
      pname = "10ten-ja-reader";
      version = "1.29.0";
      addonId = "{59812185-ea92-4cca-8ab7-cfcacee81281}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5146682/10ten_ja_reader-1.29.0.xpi";
      sha256 = "a24cac3457060a541ec886218b363f57c891fcd880f84275dd9c7972cb0758d7";
      meta = with lib;
      {
        homepage = "https://10ten.life";
        description = "Quickly translate Japanese by hovering over words. Formerly released as Rikaichamp.";
        license = licenses.gpl3;
        mozPermissions = [
          "alarms"
          "clipboardWrite"
          "contextMenus"
          "storage"
          "unlimitedStorage"
          "http://*/*"
          "https://*/*"
          "file:///*"
          "https://docs.google.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "2fas-two-factor-authentication" = buildMozillaXpiAddon {
      pname = "2fas-two-factor-authentication";
      version = "1.9.5";
      addonId = "admin@2fas.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5375836/2fas_two_factor_authentication-1.9.5.xpi";
      sha256 = "ab1003500795b3c0e5654256f2cde1fb8cd32050022c80b05b2725bd1b1fc986";
      meta = with lib;
      {
        homepage = "https://2fas.com/";
        description = "2FAS Auth Browser Extension is simple, private, and secured: one click, one tap, and your 2FA token is automatically entered!";
        license = licenses.gpl3;
        mozPermissions = [
          "activeTab"
          "tabs"
          "storage"
          "unlimitedStorage"
          "notifications"
          "contextMenus"
          "webNavigation"
          "alarms"
          "https://*/*"
          "http://*/*"
        ];
        platforms = platforms.all;
      };
    };
    "7tv-new" = buildMozillaXpiAddon {
      pname = "7tv-new";
      version = "1.12.2";
      addonId = "seventv-next@7tv.app";
      url = "https://addons.mozilla.org/firefox/downloads/file/5485068/7tv_new-1.12.2.xpi";
      sha256 = "de7bbd90a8b93b48369c1209217ea1413d79a8a524b318ffc5df1f65cc486d9c";
      meta = with lib;
      {
        description = "Improve your viewing experience with 7TV on Twitch and YouTube with new features, emotes, vanity and performance.";
        license = {
          shortName = "allrightsreserved";
          fullName = "All Rights Reserved";
          url = "https://en.wikipedia.org/w/index.php?title=All_rights_reserved&oldid=1101263186";
          free = false;
        };
        mozPermissions = [
          "storage"
          "scripting"
          "*://*.twitch.tv/*"
          "*://*.kick.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "a11ycss" = buildMozillaXpiAddon {
      pname = "a11ycss";
      version = "2.1.0";
      addonId = "a11y.css@ffoodd";
      url = "https://addons.mozilla.org/firefox/downloads/file/4403161/a11ycss-2.1.0.xpi";
      sha256 = "f531360f0466a387a753d92a36695e43b34707433aa676c6454c4621f95a47c2";
      meta = with lib;
      {
        homepage = "https://ffoodd.codeberg.page/a11y.css";
        description = "a11y.css provides warnings about possible risks and mistakes that exist in HTML code through a style sheet. This extension also provides several accessibility-related utilities.";
        license = licenses.mit;
        mozPermissions = [ "activeTab" "storage" "scripting" "tabs" "*://*/*" ];
        platforms = platforms.all;
      };
    };
    "about-sync" = buildMozillaXpiAddon {
      pname = "about-sync";
      version = "0.26.20261119.91827";
      addonId = "aboutsync@mhammond.github.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5280026/about_sync-0.26.20261119.91827.xpi";
      sha256 = "770f70d0c61769524e9ea8995aa5fd945faf299ef21c3af7510d593cca88ac20";
      meta = with lib;
      {
        homepage = "https://github.com/mhammond/aboutsync";
        description = "Show information about Firefox Sync.\nThis addon shows information about your Sync account, including showing all server data for your account. It is designed primarily for Sync developers or advanced users.";
        license = licenses.mpl20;
        mozPermissions = [ "mozillaAddons" ];
        platforms = platforms.all;
      };
    };
    "absolute-enable-right-click" = buildMozillaXpiAddon {
      pname = "absolute-enable-right-click";
      version = "1.3.9resigned1";
      addonId = "{9350bc42-47fb-4598-ae0f-825e3dd9ceba}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4274207/absolute_enable_right_click-1.3.9resigned1.xpi";
      sha256 = "46cd0be06eb1decc2095b1afd47fd11aee80db7d5576b59f8794246ef65301ff";
      meta = with lib;
      {
        description = "Force Enable Right Click &amp; Copy";
        license = licenses.bsd2;
        mozPermissions = [ "tabs" "storage" "activeTab" "<all_urls>" ];
        platforms = platforms.all;
      };
    };
    "adaptive-tab-bar-colour" = buildMozillaXpiAddon {
      pname = "adaptive-tab-bar-colour";
      version = "4.4.2";
      addonId = "ATBC@EasonWong";
      url = "https://addons.mozilla.org/firefox/downloads/file/5462307/adaptive_tab_bar_colour-4.4.2.xpi";
      sha256 = "cf5430eb0221beb72509515fa9b3839eb35c891f97c8268a1c9666a0c0feb5b8";
      meta = with lib;
      {
        homepage = "https://github.com/atbc-org/Adaptive-Tab-Bar-Colour";
        description = "Changes the color of Firefox theme to match the website’s appearance.";
        license = licenses.mit;
        mozPermissions = [
          "activeTab"
          "browserSettings"
          "management"
          "storage"
          "tabs"
          "theme"
          "http://*/*"
          "https://*/*"
        ];
        platforms = platforms.all;
      };
    };
    "adblocker-ultimate" = buildMozillaXpiAddon {
      pname = "adblocker-ultimate";
      version = "4.4.8";
      addonId = "adblockultimate@adblockultimate.net";
      url = "https://addons.mozilla.org/firefox/downloads/file/5426152/adblocker_ultimate-4.4.8.xpi";
      sha256 = "fe78d254ec93d423db75cf303d8a19f00815c0c4941a038fe66555706a1ad191";
      meta = with lib;
      {
        homepage = "https://adblockultimate.net";
        description = "Completely remove ALL ads. No “acceptable” ads or whitelisted advertisers allowed. This free extensions also helps block trackers and malware.";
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
          "http://*/*"
          "https://*/*"
          "https://*.adblockultimate.net/welcome*"
          "https://*.adblockultimate.net/*/welcome*"
        ];
        platforms = platforms.all;
      };
    };
    "add-custom-search-engine" = buildMozillaXpiAddon {
      pname = "add-custom-search-engine";
      version = "5.0";
      addonId = "{af37054b-3ace-46a2-ac59-709e4412bec6}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4464745/add_custom_search_engine-5.0.xpi";
      sha256 = "8b91bae54ef4d3b00cf7478fffc1bc005037bf6acd554d22169f95754b996e96";
      meta = with lib;
      {
        description = "Add a custom search engine to the list of available search engines in the search bar and URL bar.";
        license = licenses.mpl20;
        mozPermissions = [
          "https://paste.mozilla.org/api/"
          "https://dpaste.org/api/"
          "search"
        ];
        platforms = platforms.all;
      };
    };
    "add-to-kinopio" = buildMozillaXpiAddon {
      pname = "add-to-kinopio";
      version = "3.2";
      addonId = "{330deb4b-55e8-44d7-b4a4-560f5976dc2e}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4750011/add_to_kinopio-3.2.xpi";
      sha256 = "1dca79230c444f835c8a8862429bcacf503c49ba042b1d580110a6e166d10025";
      meta = with lib;
      {
        homepage = "https://kinopio.club";
        description = "Add cards to your Kinopio Inbox wherever you are";
        license = licenses.mit;
        mozPermissions = [ "activeTab" "contextMenus" "storage" ];
        platforms = platforms.all;
      };
    };
    "addy_io" = buildMozillaXpiAddon {
      pname = "addy_io";
      version = "3.2.2";
      addonId = "browser-extension@anonaddy";
      url = "https://addons.mozilla.org/firefox/downloads/file/5363709/addy_io-3.2.2.xpi";
      sha256 = "0a10d5f9781c55aa32478df4ec2477f2eb1376bb259c55dd43bdcea1c982c77c";
      meta = with lib;
      {
        homepage = "https://addy.io";
        description = "Open-source Anonymous Email Forwarding. Protect your real email address by using a different email alias for every site.\n\nQuickly and easily view, search, manage and create new aliases in just a few clicks using the addy.io browser extension.";
        license = licenses.mit;
        mozPermissions = [
          "storage"
          "activeTab"
          "contextMenus"
          "notifications"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "adnauseam" = buildMozillaXpiAddon {
      pname = "adnauseam";
      version = "3.29.4";
      addonId = "adnauseam@rednoise.org";
      url = "https://addons.mozilla.org/firefox/downloads/file/5248814/adnauseam-3.29.4.xpi";
      sha256 = "dfd9f2f5e81abf89907d5ddb5038fe5c0972bf24c520b5fd58d8109a50b18804";
      meta = with lib;
      {
        homepage = "https://adnauseam.io";
        description = "Blocking ads and fighting back against advertising surveillance.";
        license = licenses.gpl3;
        mozPermissions = [
          "alarms"
          "dns"
          "menus"
          "privacy"
          "publicSuffix"
          "storage"
          "tabs"
          "unlimitedStorage"
          "webNavigation"
          "webRequest"
          "webRequestBlocking"
          "management"
          "<all_urls>"
          "http://*/*"
          "https://*/*"
          "file://*/*"
          "https://easylist.to/*"
          "https://*.fanboy.co.nz/*"
          "https://filterlists.com/*"
          "https://forums.lanik.us/*"
          "https://github.com/*"
          "https://*.github.io/*"
          "https://github.com/uBlockOrigin/*"
          "https://ublockorigin.github.io/*"
          "https://*.reddit.com/r/uBlockOrigin/*"
        ];
        platforms = platforms.all;
      };
    };
    "adsum-notabs" = buildMozillaXpiAddon {
      pname = "adsum-notabs";
      version = "1.2resigned1";
      addonId = "{c9f848fb-3fb6-4390-9fc1-e4dd4d1c5122}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4274750/adsum_notabs-1.2resigned1.xpi";
      sha256 = "853674a75add207d3c9635de0a43a478eed8805c0e6b673c1f5f4a26f765eb0e";
      meta = with lib;
      {
        homepage = "https://gitlab.com/adsum/firefox-notabs";
        description = "Disable tabs completely, by always opening a new window instead.";
        license = licenses.gpl3;
        mozPermissions = [ "tabs" ];
        platforms = platforms.all;
      };
    };
    "ahrefs-seo-toolbar" = buildMozillaXpiAddon {
      pname = "ahrefs-seo-toolbar";
      version = "3.3.2";
      addonId = "ahrefs@AhrefsPteLtd";
      url = "https://addons.mozilla.org/firefox/downloads/file/5409694/ahrefs_seo_toolbar-3.3.2.xpi";
      sha256 = "3acff0af05d7ac227c9e78bcd536c0aa3b6a4b8f081fb09d42ea128f6ddf17a1";
      meta = with lib;
      {
        homepage = "https://ahrefs.com/seo-toolbar";
        description = "Save hours with a complete toolkit in one SEO extension. Insights for on-page, keyword research, and link analysis on any webpage.";
        mozPermissions = [
          "*://*/*"
          "identity"
          "tabs"
          "storage"
          "webNavigation"
          "webRequest"
          "webRequestBlocking"
        ];
        platforms = platforms.all;
      };
    };
    "alby" = buildMozillaXpiAddon {
      pname = "alby";
      version = "3.15.1";
      addonId = "extension@getalby.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5176125/alby-3.15.1.xpi";
      sha256 = "2cf43e389becd29e183720b1cb52e4d9c7b77dab82638d160845c32874e10c9f";
      meta = with lib;
      {
        homepage = "https://getAlby.com/";
        description = "Your Bitcoin Lightning wallet and companion for accessing Bitcoin and Nostr apps, payments across the globe and passwordless logins.";
        license = licenses.mit;
        mozPermissions = [
          "nativeMessaging"
          "notifications"
          "storage"
          "tabs"
          "unlimitedStorage"
          "contextMenus"
          "*://*/*"
        ];
        platforms = platforms.all;
      };
    };
    "alfred-launcher-integration" = buildMozillaXpiAddon {
      pname = "alfred-launcher-integration";
      version = "1.2.0";
      addonId = "alfredfirefox@deanishe.net";
      url = "https://addons.mozilla.org/firefox/downloads/file/3713996/alfred_launcher_integration-1.2.0.xpi";
      sha256 = "73e620f6c01dd61c7f1a9b17aae54cdcfded46214dc0b685296f9594a221f639";
      meta = with lib;
      {
        homepage = "https://github.com/deanishe/alfred-firefox";
        description = "Integrate Firefox with Alfred — Search your Firefox bookmarks &amp; history and control Firefox tabs from Alfred.";
        license = licenses.mit;
        mozPermissions = [
          "<all_urls>"
          "bookmarks"
          "downloads"
          "history"
          "tabs"
          "nativeMessaging"
        ];
        platforms = platforms.all;
      };
    };
    "ambient-light-for-youtube" = buildMozillaXpiAddon {
      pname = "ambient-light-for-youtube";
      version = "2.38.17";
      addonId = "{60493d8c-aec8-448e-a247-5d2cfa047d69}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4618615/ambient_light_for_youtube-2.38.17.xpi";
      sha256 = "ee1671da08ac5c8d094b1c087b50bd5aa89490968b22ad13b155403bf2b55b78";
      meta = with lib;
      {
        homepage = "https://github.com/WesselKroos/youtube-ambilight";
        description = "Immerse yourself in YouTube™ videos with ambient light!";
        license = licenses.mit;
        mozPermissions = [
          "storage"
          "https://www.youtube.com/*"
          "https://www.youtube.com/embed/*"
          "https://www.youtube.com/live_chat*"
        ];
        platforms = platforms.all;
      };
    };
    "amp2html" = buildMozillaXpiAddon {
      pname = "amp2html";
      version = "2.1.0";
      addonId = "{569456be-2850-4f7e-b669-71e55140ee0a}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3546077/amp2html-2.1.0.xpi";
      sha256 = "762e4032782c30d3d4805371c7730ac36255ab57f5ce5279b4849f0d4ca65790";
      meta = with lib;
      {
        homepage = "https://www.daniel.priv.no/web-extensions/amp2html.html";
        description = "Automatically redirects AMP pages to the regular web page variant.";
        license = licenses.mit;
        mozPermissions = [
          "*://t.co/*"
          "https://bing-amp.com/c/*"
          "https://*.bing-amp.com/c/*"
          "https://cdn.ampproject.org/c/*"
          "https://*.cdn.ampproject.org/c/*"
          "https://www.bing.com/amp/*"
          "https://www.google.com/amp/*"
          "webRequest"
          "webRequestBlocking"
          "http://*/*"
          "https://*/*"
        ];
        platforms = platforms.all;
      };
    };
    "anchors-reveal" = buildMozillaXpiAddon {
      pname = "anchors-reveal";
      version = "1.4.1";
      addonId = "jid1-XX0TcCGBa7GVGw@jetpack";
      url = "https://addons.mozilla.org/firefox/downloads/file/4684708/anchors_reveal-1.4.1.xpi";
      sha256 = "eceec703948580fbeec1507f6839a0a9a6c7085a4d7561d8ddad5984fac41245";
      meta = with lib;
      {
        homepage = "http://dascritch.net/post/2014/06/24/Sniffeur-d-ancre";
        description = "Reveal the anchors in a webpage";
        license = licenses.gpl3;
        mozPermissions = [ "activeTab" "scripting" "storage" "contextMenus" ];
        platforms = platforms.all;
      };
    };
    "angular-devtools" = buildMozillaXpiAddon {
      pname = "angular-devtools";
      version = "1.23.0";
      addonId = "{20a9bb38-ed7c-4faf-9aaf-7c5d241fd747}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5377734/angular_devtools-1.23.0.xpi";
      sha256 = "f737ebeccd6d9d3105ef68dd7e427441253c028f5e72b33e426ab36cfb6b2a8b";
      meta = with lib;
      {
        homepage = "https://angular.dev/tools/devtools/";
        description = "Angular DevTools extends Firefox DevTools adding Angular specific debugging and profiling capabilities.";
        license = licenses.mit;
        mozPermissions = [
          "storage"
          "http://*/*"
          "https://*/*"
          "file:///*"
          "devtools"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "animalese-typing" = buildMozillaXpiAddon {
      pname = "animalese-typing";
      version = "1.45.3";
      addonId = "dagexviii.dev@gmail.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/4494704/animalese_typing-1.45.3.xpi";
      sha256 = "850842d4f68e20715d39fab86e832fb8bbc50a518b10d76cb16949f80d4e5f13";
      meta = with lib;
      {
        description = "Plays animal crossing villager sounds whenever you type!";
        license = licenses.mpl20;
        mozPermissions = [ "scripting" "storage" "<all_urls>" ];
        platforms = platforms.all;
      };
    };
    "anki-jpdb-reader" = buildMozillaXpiAddon {
      pname = "anki-jpdb-reader";
      version = "0.8.1";
      addonId = "{67e602c3-7324-4b00-85cd-b652eb47b0f9}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5008424/anki_jpdb_reader-0.8.1.xpi";
      sha256 = "20a5ae2c50d4facd795f5acd184fbb71d5e589e5befdf7a91aeefed147dc9f92";
      meta = with lib;
      {
        homepage = "https://github.com/Kagu-chan/anki-jpdb.reader";
        description = "Japanese text parsing + sentence mining with JPDB and Anki";
        license = licenses.mit;
        mozPermissions = [ "contextMenus" "scripting" "storage" "<all_urls>" ];
        platforms = platforms.all;
      };
    };
    "annotations-restored" = buildMozillaXpiAddon {
      pname = "annotations-restored";
      version = "1.2";
      addonId = "{0731d555-4732-4047-99f9-38a388ffa044}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4002251/annotations_restored-1.2.xpi";
      sha256 = "114666c34865b32f31162e47959da3b46735f31c9166ce71fd60a97f04822c64";
      meta = with lib;
      {
        homepage = "https://github.com/isaackd/AnnotationsRestored";
        description = "Brings annotation support back to YouTube™!";
        license = licenses.gpl3;
        mozPermissions = [
          "https://storage.googleapis.com/biggest_bucket/annotations/*"
          "storage"
          "*://www.youtube.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "archivebox-exporter" = buildMozillaXpiAddon {
      pname = "archivebox-exporter";
      version = "3.3.38";
      addonId = "archivebox@tjhorner.dev";
      url = "https://addons.mozilla.org/firefox/downloads/file/5448782/archivebox_exporter-3.3.38.xpi";
      sha256 = "28041d07f0b862b4ac8315fece6e7ebd50861d28e3f1cc212588de46e379cac1";
      meta = with lib;
      {
        homepage = "https://extension.archivebox.io/";
        description = "Save pages, screenshots, and bookmarks locally or to your own ArchiveBox server.";
        license = licenses.mit;
        mozPermissions = [
          "storage"
          "alarms"
          "activeTab"
          "contextMenus"
          "unlimitedStorage"
        ];
        platforms = platforms.all;
      };
    };
    "are-na" = buildMozillaXpiAddon {
      pname = "are-na";
      version = "2.14.4";
      addonId = "{4245110a-2f3e-4f78-8303-10cae12384cc}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5307248/are_na-2.14.4.xpi";
      sha256 = "886f874adbc2bbb7135f057ff9f1e04d842ef3a14a41243c665859af9f782d1e";
      meta = with lib;
      {
        homepage = "https://www.are.na";
        description = "Assemble and connect information.";
        license = licenses.mit;
        mozPermissions = [ "activeTab" "contextMenus" "storage" "<all_urls>" ];
        platforms = platforms.all;
      };
    };
    "aria2-extension" = buildMozillaXpiAddon {
      pname = "aria2-extension";
      version = "5.1.0";
      addonId = "baptistecdr@users.noreply.github.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5457508/aria2_extension-5.1.0.xpi";
      sha256 = "d8abf29ec39c1805c4400ab58d997b3f87e517a63f119bb6fc9456dc81c2339b";
      meta = with lib;
      {
        description = "Send links, selected text, torrents and browser downloads to your Aria2 server or Motrix. Follow and control every download from the toolbar, across as many servers as you need.";
        license = licenses.mit;
        mozPermissions = [
          "contextMenus"
          "cookies"
          "downloads"
          "notifications"
          "storage"
          "activeTab"
          "alarms"
        ];
        platforms = platforms.all;
      };
    };
    "aria2-integration" = buildMozillaXpiAddon {
      pname = "aria2-integration";
      version = "1.0.0";
      addonId = "{e2488817-3d73-4013-850d-b66c5e42d505}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5173723/aria2_integration-1.0.0.xpi";
      sha256 = "3686f2245d16406edcbd596a24fa50c8121455470118001fcb1afbdd4b012461";
      meta = with lib;
      {
        description = "Replace built-in download manager. When activated, detects the download links to direct links to this add-on and send to Aria2";
        license = licenses.mit;
        mozPermissions = [
          "storage"
          "tabs"
          "notifications"
          "downloads"
          "downloads.open"
          "menus"
          "webRequest"
          "webRequestBlocking"
          "cookies"
          "nativeMessaging"
          "webNavigation"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "ask-historians-comment-helper" = buildMozillaXpiAddon {
      pname = "ask-historians-comment-helper";
      version = "1.0.6";
      addonId = "ask_historians_comment_helper@reddit";
      url = "https://addons.mozilla.org/firefox/downloads/file/4451056/ask_historians_comment_helper-1.0.6.xpi";
      sha256 = "2319bb56e08b758251cc8772b8bb94453d0bcdf32cfd9aa50d4f80dddfaf99bb";
      meta = with lib;
      {
        description = "Ask Historians Comment Helper will show an improved comment count for the sub-reddit r/AskHistorians.\nIt also allows you to monitor topics to see when they will get an answer.";
        license = licenses.gpl2;
        mozPermissions = [
          "storage"
          "*://*.reddit.com/"
          "*://*.reddit.com/hot/"
          "*://*.reddit.com/new/"
          "*://*.reddit.com/rising/"
          "*://*.reddit.com/controversial/"
          "*://*.reddit.com/top/"
          "*://*.reddit.com/gilded/"
          "*://*.reddit.com/r/askhistorians/*"
          "*://*.reddit.com/r/AskHistorians/*"
          "*://*.reddit.com/r/popular/"
          "*://*.reddit.com/r/Popular/"
          "*://*.reddit.com/r/all/"
          "*://*.reddit.com/r/All/"
        ];
        platforms = platforms.all;
      };
    };
    "audiocontext-suspender" = buildMozillaXpiAddon {
      pname = "audiocontext-suspender";
      version = "1.5.1";
      addonId = "audiocontextsuspender@h43z";
      url = "https://addons.mozilla.org/firefox/downloads/file/5480646/audiocontext_suspender-1.5.1.xpi";
      sha256 = "8ac1f82f2c70553e3192e518978dfb3a48a9e69151978daf3a27df8f83a70ead";
      meta = with lib;
      {
        description = "Suspending AudioContext instances automatically";
        license = licenses.mpl20;
        mozPermissions = [ "<all_urls>" ];
        platforms = platforms.all;
      };
    };
    "augmented-steam" = buildMozillaXpiAddon {
      pname = "augmented-steam";
      version = "6.0.2";
      addonId = "{1be309c5-3e4f-4b99-927d-bb500eb4fa88}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5445550/augmented_steam-6.0.2.xpi";
      sha256 = "91be96cd7124b0cb02b8a6c588ea270902db8cc38913caaf4cdc24953db65842";
      meta = with lib;
      {
        homepage = "https://augmentedsteam.com/";
        description = "Augments your Steam Experience";
        license = licenses.gpl3;
        mozPermissions = [
          "storage"
          "contextMenus"
          "webRequest"
          "*://store.steampowered.com/*"
          "*://steamcommunity.com/*"
          "*://steamcommunity.com/app/*"
          "*://steamcommunity.com/id/*/badges"
          "*://steamcommunity.com/id/*/badges/"
          "*://steamcommunity.com/id/*/badges/*"
          "*://steamcommunity.com/id/*/badges?*"
          "*://steamcommunity.com/profiles/*/badges"
          "*://steamcommunity.com/profiles/*/badges/"
          "*://steamcommunity.com/profiles/*/badges/*"
          "*://steamcommunity.com/profiles/*/badges?*"
          "*://steamcommunity.com//tradingcards/boostercreator"
          "*://steamcommunity.com//tradingcards/boostercreator/"
          "*://steamcommunity.com//tradingcards/boostercreator/*"
          "*://steamcommunity.com//tradingcards/boostercreator?*"
          "*://steamcommunity.com/tradingcards/boostercreator"
          "*://steamcommunity.com/tradingcards/boostercreator/"
          "*://steamcommunity.com/tradingcards/boostercreator/*"
          "*://steamcommunity.com/tradingcards/boostercreator?*"
          "*://steamcommunity.com/sharedfiles/editguide/?*"
          "*://steamcommunity.com/sharedfiles/editguide?*"
          "*://steamcommunity.com/workshop/editguide/?*"
          "*://steamcommunity.com/workshop/editguide?*"
          "*://steamcommunity.com/id/*/friends"
          "*://steamcommunity.com/id/*/friends/"
          "*://steamcommunity.com/id/*/friends/*"
          "*://steamcommunity.com/id/*/friends?*"
          "*://steamcommunity.com/profiles/*/friends"
          "*://steamcommunity.com/profiles/*/friends/"
          "*://steamcommunity.com/profiles/*/friends/*"
          "*://steamcommunity.com/profiles/*/friends?*"
          "*://steamcommunity.com/id/*/groups"
          "*://steamcommunity.com/id/*/groups/"
          "*://steamcommunity.com/id/*/groups/*"
          "*://steamcommunity.com/id/*/groups?*"
          "*://steamcommunity.com/profiles/*/groups"
          "*://steamcommunity.com/profiles/*/groups/"
          "*://steamcommunity.com/profiles/*/groups/*"
          "*://steamcommunity.com/profiles/*/groups?*"
          "*://steamcommunity.com/id/*/following"
          "*://steamcommunity.com/id/*/following/"
          "*://steamcommunity.com/id/*/following/*"
          "*://steamcommunity.com/id/*/following?*"
          "*://steamcommunity.com/profiles/*/following"
          "*://steamcommunity.com/profiles/*/following/"
          "*://steamcommunity.com/profiles/*/following/*"
          "*://steamcommunity.com/profiles/*/following?*"
          "*://steamcommunity.com/id/*/friendsthatplay/*"
          "*://steamcommunity.com/profiles/*/friendsthatplay/*"
          "*://steamcommunity.com/id/*/gamecards/*"
          "*://steamcommunity.com/profiles/*/gamecards/*"
          "*://steamcommunity.com/id/*/games"
          "*://steamcommunity.com/id/*/games/"
          "*://steamcommunity.com/id/*/games/*"
          "*://steamcommunity.com/id/*/games?*"
          "*://steamcommunity.com/profiles/*/games"
          "*://steamcommunity.com/profiles/*/games/"
          "*://steamcommunity.com/profiles/*/games/*"
          "*://steamcommunity.com/profiles/*/games?*"
          "*://steamcommunity.com/id/*/followedgames"
          "*://steamcommunity.com/id/*/followedgames/"
          "*://steamcommunity.com/id/*/followedgames/*"
          "*://steamcommunity.com/id/*/followedgames?*"
          "*://steamcommunity.com/profiles/*/followedgames"
          "*://steamcommunity.com/profiles/*/followedgames/"
          "*://steamcommunity.com/profiles/*/followedgames/*"
          "*://steamcommunity.com/profiles/*/followedgames?*"
          "*://steamcommunity.com/groups/*"
          "*://steamcommunity.com/app/*/guides"
          "*://steamcommunity.com/app/*/guides/"
          "*://steamcommunity.com/app/*/guides/*"
          "*://steamcommunity.com/app/*/guides?*"
          "*://steamcommunity.com/id/*/inventory"
          "*://steamcommunity.com/id/*/inventory/"
          "*://steamcommunity.com/id/*/inventory/*"
          "*://steamcommunity.com/id/*/inventory?*"
          "*://steamcommunity.com/profiles/*/inventory"
          "*://steamcommunity.com/profiles/*/inventory/"
          "*://steamcommunity.com/profiles/*/inventory/*"
          "*://steamcommunity.com/profiles/*/inventory?*"
          "*://steamcommunity.com/market"
          "*://steamcommunity.com/market/"
          "*://steamcommunity.com/market/*"
          "*://steamcommunity.com/market?*"
          "*://steamcommunity.com/id/*/myworkshopfiles/?*browsefilter=mysubscriptions*"
          "*://steamcommunity.com/id/*/myworkshopfiles?*browsefilter=mysubscriptions*"
          "*://steamcommunity.com/profiles/*/myworkshopfiles/?*browsefilter=mysubscriptions*"
          "*://steamcommunity.com/profiles/*/myworkshopfiles?*browsefilter=mysubscriptions*"
          "*://steamcommunity.com/id/*/home"
          "*://steamcommunity.com/id/*/home/"
          "*://steamcommunity.com/id/*/home/*"
          "*://steamcommunity.com/id/*/home?*"
          "*://steamcommunity.com/profiles/*/home"
          "*://steamcommunity.com/profiles/*/home/"
          "*://steamcommunity.com/profiles/*/home/*"
          "*://steamcommunity.com/profiles/*/home?*"
          "*://steamcommunity.com/id/*/myactivity"
          "*://steamcommunity.com/id/*/myactivity/"
          "*://steamcommunity.com/id/*/myactivity/*"
          "*://steamcommunity.com/id/*/myactivity?*"
          "*://steamcommunity.com/profiles/*/myactivity"
          "*://steamcommunity.com/profiles/*/myactivity/"
          "*://steamcommunity.com/profiles/*/myactivity/*"
          "*://steamcommunity.com/profiles/*/myactivity?*"
          "*://steamcommunity.com/id/*/friendactivitydetail/*"
          "*://steamcommunity.com/profiles/*/friendactivitydetail/*"
          "*://steamcommunity.com/id/*/status/*"
          "*://steamcommunity.com/profiles/*/status/*"
          "*://steamcommunity.com/id/*/edit/*"
          "*://steamcommunity.com/profiles/*/edit/*"
          "*://steamcommunity.com/id/*"
          "*://steamcommunity.com/profiles/*"
          "*://steamcommunity.com/id/*/recommended"
          "*://steamcommunity.com/id/*/recommended/"
          "*://steamcommunity.com/id/*/recommended/*"
          "*://steamcommunity.com/id/*/recommended?*"
          "*://steamcommunity.com/profiles/*/recommended"
          "*://steamcommunity.com/profiles/*/recommended/"
          "*://steamcommunity.com/profiles/*/recommended/*"
          "*://steamcommunity.com/profiles/*/recommended?*"
          "*://steamcommunity.com/id/*/reviews"
          "*://steamcommunity.com/id/*/reviews/"
          "*://steamcommunity.com/id/*/reviews/*"
          "*://steamcommunity.com/id/*/reviews?*"
          "*://steamcommunity.com/profiles/*/reviews"
          "*://steamcommunity.com/profiles/*/reviews/"
          "*://steamcommunity.com/profiles/*/reviews/*"
          "*://steamcommunity.com/profiles/*/reviews?*"
          "*://steamcommunity.com/sharedfiles/filedetails"
          "*://steamcommunity.com/sharedfiles/filedetails/"
          "*://steamcommunity.com/sharedfiles/filedetails/*"
          "*://steamcommunity.com/sharedfiles/filedetails?*"
          "*://steamcommunity.com/workshop/filedetails"
          "*://steamcommunity.com/workshop/filedetails/"
          "*://steamcommunity.com/workshop/filedetails/*"
          "*://steamcommunity.com/workshop/filedetails?*"
          "*://steamcommunity.com/tradeoffer/*"
          "*://steamcommunity.com/sharedfiles"
          "*://steamcommunity.com/sharedfiles/"
          "*://steamcommunity.com/sharedfiles/?*"
          "*://steamcommunity.com/sharedfiles?*"
          "*://steamcommunity.com/workshop"
          "*://steamcommunity.com/workshop/"
          "*://steamcommunity.com/workshop/?*"
          "*://steamcommunity.com/workshop?*"
          "*://*.steampowered.com/account"
          "*://*.steampowered.com/account/"
          "*://*.steampowered.com/account/?*"
          "*://*.steampowered.com/account?*"
          "*://*.steampowered.com/agecheck/*"
          "*://*.steampowered.com/app/*"
          "*://*.steampowered.com/bundle/*"
          "*://*.steampowered.com/cart"
          "*://*.steampowered.com/cart/"
          "*://*.steampowered.com/cart/*"
          "*://*.steampowered.com/cart?*"
          "*://*.steampowered.com/*"
          "*://store.steampowered.com/"
          "*://store.steampowered.com/?*"
          "*://*.steampowered.com/steamaccount/addfunds"
          "*://*.steampowered.com/steamaccount/addfunds/"
          "*://*.steampowered.com/steamaccount/addfunds/*"
          "*://*.steampowered.com/steamaccount/addfunds?*"
          "*://*.steampowered.com/digitalgiftcards/selectgiftcard"
          "*://*.steampowered.com/digitalgiftcards/selectgiftcard/"
          "*://*.steampowered.com/digitalgiftcards/selectgiftcard/*"
          "*://*.steampowered.com/digitalgiftcards/selectgiftcard?*"
          "*://store.steampowered.com/account/licenses"
          "*://store.steampowered.com/account/licenses/"
          "*://store.steampowered.com/account/licenses/*"
          "*://store.steampowered.com/account/licenses?*"
          "*://*.steampowered.com/points"
          "*://*.steampowered.com/points/"
          "*://*.steampowered.com/points/*"
          "*://*.steampowered.com/points?*"
          "*://*.steampowered.com/account/registerkey"
          "*://*.steampowered.com/account/registerkey/"
          "*://*.steampowered.com/account/registerkey/*"
          "*://*.steampowered.com/account/registerkey?*"
          "*://*.steampowered.com/search"
          "*://*.steampowered.com/search/"
          "*://*.steampowered.com/search/*"
          "*://*.steampowered.com/search?*"
          "*://*.steampowered.com/sub/*"
          "*://*.steampowered.com//wishlist"
          "*://*.steampowered.com//wishlist/"
          "*://*.steampowered.com//wishlist/*"
          "*://*.steampowered.com//wishlist?*"
          "*://*.steampowered.com/wishlist"
          "*://*.steampowered.com/wishlist/"
          "*://*.steampowered.com/wishlist/*"
          "*://*.steampowered.com/wishlist?*"
        ];
        platforms = platforms.all;
      };
    };
    "auth-helper" = buildMozillaXpiAddon {
      pname = "auth-helper";
      version = "8.0.2";
      addonId = "authenticator@mymindstorm";
      url = "https://addons.mozilla.org/firefox/downloads/file/4353166/auth_helper-8.0.2.xpi";
      sha256 = "dbab91947237df4c8597fea1b00dce05cf7faea277223f2c51090f9148812a62";
      meta = with lib;
      {
        homepage = "https://github.com/Authenticator-Extension/Authenticator";
        description = "Authenticator generates 2-Step Verification codes in your browser.";
        license = licenses.mit;
        mozPermissions = [
          "activeTab"
          "storage"
          "identity"
          "alarms"
          "scripting"
        ];
        platforms = platforms.all;
      };
    };
    "auto-referer" = buildMozillaXpiAddon {
      pname = "auto-referer";
      version = "0.8.53";
      addonId = "{f6a3df9c-c297-46a1-bb84-d9cb00b314f0}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4561344/auto_referer-0.8.53.xpi";
      sha256 = "10ec932a4bf6de382db80696a84e86716a4b81694c668a654ccfdf9cc0e9b626";
      meta = with lib;
      {
        homepage = "https://garywill.github.io";
        description = "Control HTTP referer to protect privacy and not break web. And this is the addon (maybe the only one?) that deals with the 'document.referrer' bug";
        license = licenses.gpl2;
        mozPermissions = [
          "webRequest"
          "webRequestBlocking"
          "*://*/*"
          "ws://*/*"
          "wss://*/*"
          "<all_urls>"
          "contextMenus"
          "tabs"
          "storage"
        ];
        platforms = platforms.all;
      };
    };
    "auto-reject-cookies" = buildMozillaXpiAddon {
      pname = "auto-reject-cookies";
      version = "1.7.3";
      addonId = "auto-reject-cookies@example.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/4751838/auto_reject_cookies-1.7.3.xpi";
      sha256 = "93cede331f63169378188502e52f87bd41b672b2af0d5c62709eaa4153b3ab2d";
      meta = with lib;
      {
        homepage = "https://github.com/mjkuniversal/auto-reject-cookies";
        description = "Automatically rejects cookie consent banners and sends Global Privacy Control signals. Supports 25+ consent platforms in 10+ languages. No data collection.";
        license = licenses.mit;
        mozPermissions = [
          "storage"
          "activeTab"
          "tabs"
          "webRequest"
          "webRequestBlocking"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "auto-sort-bookmarks" = buildMozillaXpiAddon {
      pname = "auto-sort-bookmarks";
      version = "3.4.5";
      addonId = "sortbookmarks@bouanto";
      url = "https://addons.mozilla.org/firefox/downloads/file/3948412/auto_sort_bookmarks-3.4.5.xpi";
      sha256 = "8cbeb04f2c46dcd28a6762c7a4ebd617124a8b1854a94fec15af37fd247b86fd";
      meta = with lib;
      {
        homepage = "https://github.com/eric-bixby/auto-sort-bookmarks-webext";
        description = "Sort bookmarks by multiple criteria";
        license = licenses.gpl3;
        mozPermissions = [ "bookmarks" "downloads" "history" "storage" "tabs" ];
        platforms = platforms.all;
      };
    };
    "auto-tab-discard" = buildMozillaXpiAddon {
      pname = "auto-tab-discard";
      version = "0.7.7";
      addonId = "{c2c003ee-bd69-42a2-b0e9-6f34222cb046}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5111461/auto_tab_discard-0.7.7.xpi";
      sha256 = "cdd4d4467e7e091469f6edad0213461d90736f6e7fc8234666525cca763753c3";
      meta = with lib;
      {
        homepage = "https://webextension.org/listing/tab-discard.html";
        description = "Increase browser speed and reduce memory load and when you have numerous open tabs.";
        license = licenses.mpl20;
        mozPermissions = [
          "idle"
          "storage"
          "contextMenus"
          "notifications"
          "alarms"
          "scripting"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "automatic-dark" = buildMozillaXpiAddon {
      pname = "automatic-dark";
      version = "1.4.3";
      addonId = "{9ed7d361-ccd9-4cad-9846-977da2651fb5}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4947744/automatic_dark-1.4.3.xpi";
      sha256 = "ec7283505f938c55ada35fe29c8aff63118ab07e77d5deb3baee10dadb6aae25";
      meta = with lib;
      {
        homepage = "https://github.com/skhzhang/time-based-themes/";
        description = "Automatically change Firefox's theme based on the time.";
        license = licenses.mit;
        mozPermissions = [
          "alarms"
          "browserSettings"
          "management"
          "storage"
          "theme"
        ];
        platforms = platforms.all;
      };
    };
    "aw-watcher-web" = buildMozillaXpiAddon {
      pname = "aw-watcher-web";
      version = "0.6.2";
      addonId = "{ef87d84c-2127-493f-b952-5b4e744245bc}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5472305/aw_watcher_web-0.6.2.xpi";
      sha256 = "53f49dae282c4b5f77305092bbc6b5bb3f4d64ee787d5696326ef72b357fd28a";
      meta = with lib;
      {
        homepage = "https://github.com/ActivityWatch/aw-watcher-web";
        description = "This extension logs the current tab and your browser activity to ActivityWatch.";
        license = licenses.mpl20;
        mozPermissions = [
          "tabs"
          "alarms"
          "notifications"
          "activeTab"
          "storage"
          "http://127.0.0.1:5600/api/*"
          "http://127.0.0.1:5666/api/*"
        ];
        platforms = platforms.all;
      };
    };
    "awesome-rss" = buildMozillaXpiAddon {
      pname = "awesome-rss";
      version = "1.3.6resigned1";
      addonId = "{97d566da-42c5-4ef4-a03b-5a2e5f7cbcb2}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4272927/awesome_rss-1.3.6resigned1.xpi";
      sha256 = "383981387b37cba3ba1931235dfa58cb8b76ec7dff6195d1adbfde221a26c36b";
      meta = with lib;
      {
        description = "Puts an RSS/Atom subscribe button back in URL bar.\n\nSupports \"Live Bookmarks\" (built-in), Feedly, &amp; Inoreader";
        license = licenses.gpl3;
        mozPermissions = [ "tabs" "storage" "<all_urls>" ];
        platforms = platforms.all;
      };
    };
    "aws-extend-switch-roles3" = buildMozillaXpiAddon {
      pname = "aws-extend-switch-roles3";
      version = "6.2.1";
      addonId = "aws-extend-switch-roles@toshi.tilfin.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/4889102/aws_extend_switch_roles3-6.2.1.xpi";
      sha256 = "9c6466605202c58eb0d4d347603ccdedc97b0c560329835e75fa7e9e308acc38";
      meta = with lib;
      {
        homepage = "https://github.com/tilfinltd/aws-extend-switch-roles";
        description = "Extend your AWS IAM switching roles. You can set the configuration by aws config format";
        license = licenses.mit;
        mozPermissions = [
          "activeTab"
          "storage"
          "https://*.console.aws.amazon.com/*"
          "https://health.aws.amazon.com/*"
          "https://lightsail.aws.amazon.com/*"
          "https://*.console.amazonaws-us-gov.com/*"
          "https://phd.amazonaws-us-gov.com/*"
          "https://*.console.amazonaws.cn/*"
          "https://health.amazonaws.cn/*"
          "https://*.console.amazonaws-eusc.eu/*"
          "https://health.amazonaws-eusc.eu/*"
        ];
        platforms = platforms.all;
      };
    };
    "bandcamp-player-volume-control" = buildMozillaXpiAddon {
      pname = "bandcamp-player-volume-control";
      version = "1.0.3";
      addonId = "{308ec088-284a-40fe-ae14-7c917526f694}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4084124/bandcamp_player_volume_control-1.0.3.xpi";
      sha256 = "16c2e385faf56728d6467d3352ce410388daf377b5994d559e8cf88b524c143c";
      meta = with lib;
      {
        homepage = "https://github.com/butterknight/bandcamp-volume-control";
        description = "It's a volume control for Bandcamp audio player. The extension adds another slider (somewhere around the one that controls the track progress) to control the volume.";
        license = licenses.asl20;
        mozPermissions = [
          "storage"
          "https://*.bandcamp.com/*"
          "https://music.monstercat.com/*"
          "https://shop.attackthemusic.com/*"
          "https://listen.20buckspin.com/*"
          "https://halleylabs.com/*"
          "https://music.dynatronsynth.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "batchcamp" = buildMozillaXpiAddon {
      pname = "batchcamp";
      version = "2.2.2";
      addonId = "{d44fa1f9-1400-401d-a79e-650d466ec6d6}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5470000/batchcamp-2.2.2.xpi";
      sha256 = "bebedd5ce79e3d29103c81c8252f618b047a00ebcdccdc6bfebb5fdbd79cf752";
      meta = with lib;
      {
        homepage = "https://deejay.tools";
        description = "Bulk download your entire Bandcamp collection or purchases at once, in any format including FLAC, WAV and MP3.";
        license = licenses.mit;
        mozPermissions = [
          "storage"
          "downloads"
          "cookies"
          "https://bandcamp.com/*"
          "https://*.bandcamp.com/*"
          "https://*.bcbits.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "behave" = buildMozillaXpiAddon {
      pname = "behave";
      version = "0.9.7.1";
      addonId = "{17c7f098-dbb8-4f15-ad39-8b578da80f7e}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3606644/behave-0.9.7.1.xpi";
      sha256 = "983b43da26b49df421186c5d550b27aad36e38761089c032eb18441d3ffd21d9";
      meta = with lib;
      {
        description = "A monitoring browser extension for pages acting as bad boys";
        license = licenses.gpl3;
        mozPermissions = [
          "webRequest"
          "webRequestBlocking"
          "notifications"
          "storage"
          "<all_urls>"
          "tabs"
        ];
        platforms = platforms.all;
      };
    };
    "behind-the-overlay-revival" = buildMozillaXpiAddon {
      pname = "behind-the-overlay-revival";
      version = "1.8.3";
      addonId = "{c0e1baea-b4cb-4b62-97f0-278392ff8c37}";
      url = "https://addons.mozilla.org/firefox/downloads/file/1749632/behind_the_overlay_revival-1.8.3.xpi";
      sha256 = "95c9b03c87f2d02cae3625d85b3aab286b01647c84752811fb0be9b49b3f6a22";
      meta = with lib;
      {
        homepage = "https://gitlab.com/ivanruvalcaba/BehindTheOverlayRevival";
        description = "Click to close any overlay popup on any website.";
        license = licenses.gpl3;
        mozPermissions = [ "activeTab" "menus" "storage" "tabs" ];
        platforms = platforms.all;
      };
    };
    "belgium-eid" = buildMozillaXpiAddon {
      pname = "belgium-eid";
      version = "1.0.32";
      addonId = "belgiumeid@eid.belgium.be";
      url = "https://addons.mozilla.org/firefox/downloads/file/3736679/belgium_eid-1.0.32.xpi";
      sha256 = "b76cdb139f08b8778094cf7594d5f8adb8962f3b79b10ab7e746f53d175263bc";
      meta = with lib;
      {
        homepage = "https://eid.belgium.be/";
        description = "Use the Belgian electronic identity card (eID) in Firefox";
        license = licenses.lgpl3;
        mozPermissions = [ "pkcs11" "notifications" "https://*.belgium.be/*" ];
        platforms = platforms.all;
      };
    };
    "better-canvas" = buildMozillaXpiAddon {
      pname = "better-canvas";
      version = "10.1.1";
      addonId = "{8927f234-4dd9-48b1-bf76-44a9e153eee0}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5383058/better_canvas-10.1.1.xpi";
      sha256 = "5348137cc31e89c4c03885255f0ce2e6710d62dc095574c84b1dd6f8a7565311";
      meta = with lib;
      {
        homepage = "https://bettercampus.com";
        description = "School, but easier. Dark mode, themes, a GPA calculator, a to-do list for every due date and AI study notes for Canvas, Brightspace, Blackboard, Moodle and any LMS. Used by 3M+ students.";
        license = licenses.mpl20;
        mozPermissions = [
          "storage"
          "tabs"
          "<all_urls>"
          "https://app.bettercampus.com/*"
          "https://ext.bettercampus.com/*"
          "https://calendar.google.com/*"
          "https://tasks.google.com/*"
          "https://outlook.live.com/calendar/*"
          "https://outlook.office.com/calendar/*"
          "https://outlook.office365.com/calendar/*"
          "https://*.quizlet.com/*"
          "https://quizlet.com/*"
          "https://*.bettercampus.com/payment-success*"
          "https://bettercampus.com/community/themes/*"
          "https://bettercampus.com/themes*"
          "https://ext.bettercampus.com/themes*"
          "https://canvadocs.instructure.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "better-darker-docs" = buildMozillaXpiAddon {
      pname = "better-darker-docs";
      version = "1.1.1";
      addonId = "batterdarkerdocs@threethan.github.io";
      url = "https://addons.mozilla.org/firefox/downloads/file/4190471/better_darker_docs-1.1.1.xpi";
      sha256 = "427269938272afd2eaed49f676238b86750ee0196b89229e2c8c1ac603aaf9d0";
      meta = with lib;
      {
        description = "Gives Google Docs, Sheets, Slides, and Drawings a proper dark mode based on system theme, plus clearer text";
        license = licenses.mit;
        mozPermissions = [
          "storage"
          "*://docs.google.com/*"
          "*://docs.google.com/document*"
          "*://docs.google.com/spreadsheet*"
          "*://docs.google.com/presentation*"
        ];
        platforms = platforms.all;
      };
    };
    "better-history-ng" = buildMozillaXpiAddon {
      pname = "better-history-ng";
      version = "2.3.0";
      addonId = "{058af685-fc17-47a4-991a-bab91a89533d}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4937864/better_history_ng-2.3.0.xpi";
      sha256 = "aeb122e934873fa207a841412f69f3bb7cdfdffe49cb383e1a51d7033205ca62";
      meta = with lib;
      {
        homepage = "https://github.com/Christoph-Wagner/firefox-better-history-ng";
        description = "A Better History page for Firefox, inspired by Vivaldi. \n\nIssues and suggestions on Github: https://github.com/Christoph-Wagner/firefox-better-history-ng";
        license = licenses.unlicense;
        mozPermissions = [ "history" "storage" ];
        platforms = platforms.all;
      };
    };
    "better-saml-account-chooser" = buildMozillaXpiAddon {
      pname = "better-saml-account-chooser";
      version = "1.2";
      addonId = "@zenker-ben-better-saml-account-chooser";
      url = "https://addons.mozilla.org/firefox/downloads/file/4635115/better_saml_account_chooser-1.2.xpi";
      sha256 = "73b5753508a32a776c9ea7cf92a891e15ed4e51849fa329d9fd9340975724f75";
      meta = with lib;
      {
        description = "An improved cloud SAML account chooser experience.";
        license = licenses.mit;
        mozPermissions = [
          "scripting"
          "storage"
          "https://signin.aws.amazon.com/saml"
        ];
        platforms = platforms.all;
      };
    };
    "betterttv" = buildMozillaXpiAddon {
      pname = "betterttv";
      version = "7.7.36";
      addonId = "firefox@betterttv.net";
      url = "https://addons.mozilla.org/firefox/downloads/file/5396914/betterttv-7.7.36.xpi";
      sha256 = "ba3919e3ef0f62813bcc783e2a6c7e56e7ce045af07a8aac5723e239adacdfa1";
      meta = with lib;
      {
        homepage = "https://betterttv.com";
        description = "Enhances Twitch and YouTube with new features, emotes, and more.";
        license = {
          shortName = "betterttv";
          fullName = "BetterTTV Terms of Service";
          url = "https://betterttv.com/terms";
          free = false;
        };
        mozPermissions = [ "scripting" "activeTab" "*://*.twitch.tv/*" ];
        platforms = platforms.all;
      };
    };
    "beyond-20" = buildMozillaXpiAddon {
      pname = "beyond-20";
      version = "2.21.0";
      addonId = "beyond20@kakaroto.homelinux.net";
      url = "https://addons.mozilla.org/firefox/downloads/file/5035984/beyond_20-2.21.0.xpi";
      sha256 = "00867048ab3021073fef6a1ccb1f8bc8c2d4de2ffd236fb9516b3fc9359a094a";
      meta = with lib;
      {
        homepage = "https://beyond20.here-for-more.info";
        description = "Integrates the D&amp;D Beyond Character Sheet into Roll20 and Foundry VTT.";
        license = licenses.gpl3;
        mozPermissions = [
          "activeTab"
          "tabs"
          "storage"
          "*://beyond20.kicks-ass.org/roll"
          "*://app.roll20.net/editor/"
          "*://*.dndbeyond.com/*"
          "*://*.forge-vtt.com/game"
          "*://*.dndbeyond.com/*characters/*"
          "*://*.dndbeyond.com/characters"
          "*://*.dndbeyond.com/monsters/*"
          "*://*.dndbeyond.com/vehicles/*"
          "*://*.dndbeyond.com/spells/*"
          "*://*.dndbeyond.com/my-encounters"
          "*://*.dndbeyond.com/encounters/*"
          "*://*.dndbeyond.com/combat-tracker/*"
          "*://*.dndbeyond.com/equipment/*"
          "*://*.dndbeyond.com/magic-items/*"
          "*://*.dndbeyond.com/feats/*"
          "*://*.dndbeyond.com/sources/*"
          "*://*.dndbeyond.com/classes/*"
          "*://*.dndbeyond.com/races/*"
          "*://*.dndbeyond.com/species/*"
          "*://*.dndbeyond.com/backgrounds/*"
          "*://app.roll20.net/editor/*"
        ];
        platforms = platforms.all;
      };
    };
    "bibbot" = buildMozillaXpiAddon {
      pname = "bibbot";
      version = "0.40.8";
      addonId = "voebbot@stefanwehrmeyer.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/4606516/bibbot-0.40.8.xpi";
      sha256 = "7ce66cef18946af215cde623ade6fee5848a9118a39b7a2b8de2cc78476ae3ea";
      meta = with lib;
      {
        homepage = "https://github.com/stefanw/bibbot";
        description = "Durch ein Bibliothekskonto mit Pressedatenbankzugriff entfernt dieses Add-On die Paywall bei deutschen Nachrichtenseiten. Ein solches Bibliothekskonto ist Voraussetzung zur Nutzung des Add-On.";
        license = licenses.gpl3;
        mozPermissions = [
          "activeTab"
          "tabs"
          "storage"
          "scripting"
          "https://www.spiegel.de/*"
          "https://www.zeit.de/*"
          "https://www.wiwo.de/*"
          "https://www.welt.de/*"
          "https://www.tagesspiegel.de/*"
          "https://www.sueddeutsche.de/*"
          "https://sz-magazin.sueddeutsche.de/*"
          "https://www.handelsblatt.com/*"
          "https://www.berliner-zeitung.de/*"
          "https://www.morgenpost.de/*"
          "https://www.nordkurier.de/*"
          "https://www.abendblatt.de/*"
          "https://www.moz.de/*"
          "https://www.noz.de/*"
          "https://www.waz.de/*"
          "https://www.heise.de/*"
          "https://www.maz-online.de/*"
          "https://www.lr-online.de/*"
          "https://www.nachrichten.at/*"
          "https://ga.de/*"
          "https://www.ksta.de/*"
          "https://www.rundschau-online.de/*"
          "https://rp-online.de/*"
          "https://www.tagesanzeiger.ch/*"
          "https://www.falter.at/*"
          "https://www.stuttgarter-zeitung.de/*"
          "https://www.stuttgarter-nachrichten.de/*"
          "https://www.ostsee-zeitung.de/*"
          "https://www.stimme.de/*"
          "https://kurier.at/*"
          "https://freizeit.at/*"
          "https://www.diepresse.com/*"
          "https://www.sn.at/*"
          "https://www.kleinezeitung.at/*"
          "https://www.vn.at/*"
          "https://www.thueringer-allgemeine.de/*"
          "https://www.mopo.de/*"
          "https://www.saechsische.de/*"
          "https://www.freiepresse.de/*"
          "https://www.haz.de/*"
          "https://www.lvz.de/*"
          "https://www.dnn.de/*"
          "https://www.swp.de/*"
          "https://www.ruhrnachrichten.de/*"
          "https://www.businessinsider.de/*"
          "https://www.badische-zeitung.de/*"
          "https://www.stern.de/*"
          "https://www.mittelbayerische.de/*"
          "https://www.tagblatt.de/*"
          "https://www.mz.de/*"
          "https://www.capital.de/*"
          "https://www.iz.de/*"
          "https://www.shz.de/*"
          "https://www.aerztezeitung.de/*"
          "https://www.geo.de/*"
          "https://www.nzz.ch/*"
          "https://www.manager-magazin.de/*"
          "https://www.nwzonline.de/*"
          "https://www.saarbruecker-zeitung.de/*"
          "https://www.idowa.de/*"
          "https://www.aachener-zeitung.de/*"
          "https://www.nn.de/*"
        ];
        platforms = platforms.all;
      };
    };
    "bilibili-clean-homepage" = buildMozillaXpiAddon {
      pname = "bilibili-clean-homepage";
      version = "1.1.0";
      addonId = "bilibili-clean-homepage@dzming.li";
      url = "https://addons.mozilla.org/firefox/downloads/file/4929366/bilibili_clean_homepage-1.1.0.xpi";
      sha256 = "cb8571e6eed4c9969da2c23f1688066509eed74a875e5ef2c77b7f45420638e2";
      meta = with lib;
      {
        description = "屏蔽B站首页视频推荐，只保留搜索框和导航栏.";
        license = licenses.agpl3Only;
        mozPermissions = [ "*://www.bilibili.com/*" ];
        platforms = platforms.all;
      };
    };
    "biliflashdrop" = buildMozillaXpiAddon {
      pname = "biliflashdrop";
      version = "0.25.3";
      addonId = "biliflashdrop@nkbe.top";
      url = "https://addons.mozilla.org/firefox/downloads/file/5463687/biliflashdrop-0.25.3.xpi";
      sha256 = "e338811608d97a794b2c4ecd573add82b30e555dd6866ec471c7547edee7009f";
      meta = with lib;
      {
        description = "Skip sponsors, intros, outros, and reminders on Bilibili videos automatically, or jump straight to highlights.";
        license = licenses.gpl3;
        mozPermissions = [
          "storage"
          "alarms"
          "scripting"
          "https://*.bilibili.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "binnen-i-be-gone" = buildMozillaXpiAddon {
      pname = "binnen-i-be-gone";
      version = "3.1.1";
      addonId = "{b65d7d9a-4ec0-4974-b07f-83e30f6e973f}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3862807/binnen_i_be_gone-3.1.1.xpi";
      sha256 = "15a369100cfc5d34d9bc4eaae6f9cc76d817bbebd9554b3b47e84719d93d4564";
      meta = with lib;
      {
        description = "This add-on likely is only useful for users who speak German or visit German language websites  - it will remove so called \"Binnen-Is\" on webpages.";
        license = licenses.gpl3;
        mozPermissions = [ "storage" "http://*/*" "https://*/*" ];
        platforms = platforms.all;
      };
    };
    "bionic-reader" = buildMozillaXpiAddon {
      pname = "bionic-reader";
      version = "1.6.25";
      addonId = "{c2ecdf60-7077-4bfa-b9c2-4892a8ded8c6}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4218879/bionic_reader-1.6.25.xpi";
      sha256 = "d759562525f8db7d066c72bee662ab93f28c530a947adec579c5094bc1034aa4";
      meta = with lib;
      {
        description = "- Apply Bionic Reading style with adjustable strength to a webpage.\n- Adjustable vowels for different languages.\n- Adjustable font family, font size, font weight and font opacity.\n- Support Unicode characters.\n- Apply dark mode to a webpage.";
        license = licenses.mpl20;
        mozPermissions = [ "storage" "tabs" "<all_urls>" ];
        platforms = platforms.all;
      };
    };
    "bitwarden" = buildMozillaXpiAddon {
      pname = "bitwarden";
      version = "2026.11.3";
      addonId = "{446900e4-71c2-419f-a6a7-df9c091e268b}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5492877/bitwarden_password_manager-2026.11.3.xpi";
      sha256 = "a0dd86d3aaac4ac187ca7a28d79b4afa07768a8a0ef5dc0c2be2dd26cbccada0";
      meta = with lib;
      {
        homepage = "https://bitwarden.com";
        description = "Securely store, share, and autofill passwords and passkeys anywhere.";
        mozPermissions = [
          "<all_urls>"
          "*://*/*"
          "alarms"
          "clipboardRead"
          "clipboardWrite"
          "contextMenus"
          "idle"
          "storage"
          "tabs"
          "unlimitedStorage"
          "webNavigation"
          "webRequest"
          "webRequestBlocking"
          "notifications"
          "file:///*"
        ];
        platforms = platforms.all;
      };
    };
    "block-website" = buildMozillaXpiAddon {
      pname = "block-website";
      version = "0.6.2";
      addonId = "{54e2eb33-18eb-46ad-a4e4-1329c29f6e17}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5002324/block_website-0.6.2.xpi";
      sha256 = "b81edcb1eca28055328e3af50c019aaee654c0aa630563f0442dad1d5467bb2b";
      meta = with lib;
      {
        homepage = "https://webextension.org/listing/block-site.html";
        description = "A customizable, password-protected website blocker and redirector.";
        license = licenses.mpl20;
        mozPermissions = [
          "activeTab"
          "storage"
          "notifications"
          "alarms"
          "contextMenus"
          "declarativeNetRequestWithHostAccess"
          "idle"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "blocktube" = buildMozillaXpiAddon {
      pname = "blocktube";
      version = "0.4.8";
      addonId = "{58204f8b-01c2-4bbc-98f8-9a90458fd9ef}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4687568/blocktube-0.4.8.xpi";
      sha256 = "bbf961f757e9667b95b9331b6160ad58c8450f758d8eb92cf6c23b37d15e4bb1";
      meta = with lib;
      {
        homepage = "https://github.com/amitbl/blocktube";
        description = "YouTube™ Content Blocker\nBlock channels and videos from YouTube™\nFast and easy";
        license = licenses.gpl3;
        mozPermissions = [
          "storage"
          "unlimitedStorage"
          "https://www.youtube.com/*"
          "https://m.youtube.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "blueprint-mcp-for-firefox" = buildMozillaXpiAddon {
      pname = "blueprint-mcp-for-firefox";
      version = "1.9.23";
      addonId = "blueprint-mcp@railsblueprint.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5310957/blueprint_mcp_for_firefox-1.9.23.xpi";
      sha256 = "3c2a22c671cfd423b634e1a237a3d8519cfcbe1ae4ee024aca5fd6e34c29caae";
      meta = with lib;
      {
        description = "Give Claude Code and other AI assistants direct control of your real Firefox browser through the Model Context Protocol. Stay logged in, bypass bot detection, automate authenticated workflows.";
        license = licenses.mit;
        mozPermissions = [
          "tabs"
          "activeTab"
          "webNavigation"
          "webRequest"
          "storage"
          "management"
          "scripting"
          "alarms"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "bonjourr-startpage" = buildMozillaXpiAddon {
      pname = "bonjourr-startpage";
      version = "22.3.0";
      addonId = "{4f391a9e-8717-4ba6-a5b1-488a34931fcb}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4893547/bonjourr_startpage-22.3.0.xpi";
      sha256 = "240dc1385a1110b288720160cef9cdee7165614d08583323fe0961dda18f74d5";
      meta = with lib;
      {
        homepage = "https://bonjourr.fr";
        description = "A beautiful and customizable new tab page inspired by iOS, designed for a calm and focused browsing experience.";
        license = licenses.gpl3;
        mozPermissions = [ "storage" ];
        platforms = platforms.all;
      };
    };
    "bookmark-search-plus-2" = buildMozillaXpiAddon {
      pname = "bookmark-search-plus-2";
      version = "2.0.141";
      addonId = "bookmarksearchplus2@aafn.org";
      url = "https://addons.mozilla.org/firefox/downloads/file/5495281/bookmark_search_plus_2-2.0.141.xpi";
      sha256 = "4214238c7971a648d4b35c70712788bf3e325e15b741463a1b111f5c32216ef6";
      meta = with lib;
      {
        homepage = "https://github.com/aaFn/Bookmark-search-plus-2/wiki";
        description = "Search for both bookmarks and folders. Find exact location in bookmark tree (show parent folder, go parent folder). Advanced filters and searches, use regex.";
        license = licenses.mpl20;
        mozPermissions = [
          "<all_urls>"
          "storage"
          "unlimitedStorage"
          "tabs"
          "bookmarks"
          "history"
          "browserSettings"
          "topSites"
          "menus"
          "menus.overrideContext"
          "theme"
        ];
        platforms = platforms.all;
      };
    };
    "bookmarkhub" = buildMozillaXpiAddon {
      pname = "bookmarkhub";
      version = "1.0.3";
      addonId = "{9c37f9a3-ea04-4a2b-9fcc-c7a814c14311}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4855532/bookmarkhub-1.0.3.xpi";
      sha256 = "f4ea031f8163cb1f64312f69c5aa07ffe56108e3f6255fc83b3c0fe7ccb1ce51";
      meta = with lib;
      {
        homepage = "https://www.github.com/dudor/BookmarkHub";
        description = "BookmarkHub,sync bookmarks across different browsers";
        mozPermissions = [
          "bookmarks"
          "storage"
          "alarms"
          "notifications"
          "identity"
        ];
        platforms = platforms.all;
      };
    };
    "boring-rss" = buildMozillaXpiAddon {
      pname = "boring-rss";
      version = "0.5";
      addonId = "{45d4d1a3-4faa-42b7-9747-bcf2153310cd}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3660917/boring_rss-0.5.xpi";
      sha256 = "23da27d92980bf0793cabf9722813a45cbf55a24a44434a217c3d38af4b2cdfb";
      meta = with lib;
      {
        homepage = "https://git.sr.ht/~tomf/boring-rss";
        description = "A low-permission button to find RSS/Atom feeds in the current page.";
        license = licenses.gpl3;
        mozPermissions = [ "activeTab" ];
        platforms = platforms.all;
      };
    };
    "bramble" = buildMozillaXpiAddon {
      pname = "bramble";
      version = "1.50.0";
      addonId = "firefox@bramble.app";
      url = "https://addons.mozilla.org/firefox/downloads/file/5501586/bramble-1.50.0.xpi";
      sha256 = "6bdfdb4ba7dd482af6da19a7398275deabe32cdda232d064c620ad7344243d25";
      meta = with lib;
      {
        homepage = "https://bramble.sh";
        description = "Free, open source password manager. Your vault stays encrypted on your own devices and syncs between them, with no account and no server holding it.";
        license = licenses.gpl3;
        mozPermissions = [
          "storage"
          "unlimitedStorage"
          "alarms"
          "idle"
          "clipboardWrite"
          "identity"
          "webRequest"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "brandon1024-find" = buildMozillaXpiAddon {
      pname = "brandon1024-find";
      version = "2.2.1";
      addonId = "{6fa42eda-38ca-4126-96d5-3163f0de6900}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3825098/brandon1024_find-2.2.1.xpi";
      sha256 = "54f29a6839a83ef6b07f9fbeae1e6e7697d8416f16ce45d3bdc17ec5d8a243ca";
      meta = with lib;
      {
        homepage = "https://github.com/brandon1024/find/";
        description = "A find-in-page extension with support for regular expressions.";
        license = licenses.gpl3;
        mozPermissions = [
          "tabs"
          "activeTab"
          "storage"
          "contextMenus"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "british-english-dictionary-2" = buildMozillaXpiAddon {
      pname = "british-english-dictionary-2";
      version = "5.0.0";
      addonId = "marcoagpinto@mail.telepac.pt";
      url = "https://addons.mozilla.org/firefox/downloads/file/5507686/british_english_dictionary_2-5.0.0.xpi";
      sha256 = "ee236d08d4fb321e98ceea74b2caa1a307630b36983e10ad28bb89294c13d903";
      meta = with lib;
      {
        homepage = "https://proofingtoolgui.org";
        description = "A fork of Mark Tyndall's add-on, based on David Bartlett's \nBritish Dictionary R1.19 for Firefox, Thunderbird and SeaMonkey.";
        license = licenses.lgpl3;
        mozPermissions = [];
        platforms = platforms.all;
      };
    };
    "brotab" = buildMozillaXpiAddon {
      pname = "brotab";
      version = "1.4.0";
      addonId = "brotab_mediator@example.org";
      url = "https://addons.mozilla.org/firefox/downloads/file/3955334/brotab-1.4.0.xpi";
      sha256 = "1966f39933fadcc0d8b4a2344111d241874dc6ffec4fe8c261e3703be1d32e17";
      meta = with lib;
      {
        homepage = "https://github.com/balta2ar/brotab/";
        description = "Control your Firefox's tabs from command line";
        license = licenses.mit;
        mozPermissions = [ "nativeMessaging" "tabs" "activeTab" "<all_urls>" ];
        platforms = platforms.all;
      };
    };
    "browserpass" = buildMozillaXpiAddon {
      pname = "browserpass";
      version = "3.13.0";
      addonId = "browserpass@maximbaz.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5132603/browserpass_ce-3.13.0.xpi";
      sha256 = "aeb5416553b4c880cff0a7a93717d40d32786b32b9fafefb11528bd5c501f979";
      meta = with lib;
      {
        homepage = "https://github.com/browserpass/browserpass-extension";
        description = "Browserpass is a browser extension for Firefox and Chrome to retrieve login details from zx2c4's pass (passwordstore.org) straight from your browser. Tags: passwordstore, password store, password manager, passwordmanager, gpg";
        license = licenses.isc;
        mozPermissions = [
          "activeTab"
          "alarms"
          "tabs"
          "clipboardRead"
          "clipboardWrite"
          "nativeMessaging"
          "notifications"
          "scripting"
          "storage"
          "webRequest"
          "webRequestAuthProvider"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "bulgarian-dictionary" = buildMozillaXpiAddon {
      pname = "bulgarian-dictionary";
      version = "4.4.5";
      addonId = "bg-BG@dictionaries.addons.mozilla.org";
      url = "https://addons.mozilla.org/firefox/downloads/file/4639627/bulgarian_dictionary-4.4.5.xpi";
      sha256 = "3da251e7568556d1e90fd2826ce9b76f89d9c1e6b12e91341ce0e0fec684826b";
      meta = with lib;
      {
        homepage = "http://bgoffice.sourceforge.net/";
        description = "Bulgarian spellchecking...";
        license = licenses.mpl20;
        mozPermissions = [];
        platforms = platforms.all;
      };
    };
    "bulkurlopener" = buildMozillaXpiAddon {
      pname = "bulkurlopener";
      version = "1.11.3";
      addonId = "{c5b32a48-5514-4a46-81f2-075ebf3cbc29}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3964817/bulkurlopener-1.11.3.xpi";
      sha256 = "7de50750a715d1c21a6d42b6526c323d4b0b1758b32aabf64c3280082be718c1";
      meta = with lib;
      {
        homepage = "https://bulkurlopener.com";
        description = "Allows user to open a list of url in one click.";
        license = licenses.mit;
        mozPermissions = [ "tabs" "storage" "contextMenus" ];
        platforms = platforms.all;
      };
    };
    "buster-captcha-solver" = buildMozillaXpiAddon {
      pname = "buster-captcha-solver";
      version = "3.4.2";
      addonId = "{e58d3966-3d76-4cd9-8552-1582fbc800c1}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5265688/buster_captcha_solver-3.4.2.xpi";
      sha256 = "6b0add6aa1d283e1c18937554505bc613ceffbf0c08f8f3fdee2714982dc7689";
      meta = with lib;
      {
        homepage = "https://github.com/dessant/buster#readme";
        description = "Save time by asking Buster to solve CAPTCHAs for you.";
        license = licenses.gpl3;
        mozPermissions = [
          "storage"
          "notifications"
          "webRequest"
          "webRequestBlocking"
          "webNavigation"
          "nativeMessaging"
          "<all_urls>"
          "scripting"
          "https://google.com/recaptcha/api2/bframe*"
          "https://www.google.com/recaptcha/api2/bframe*"
          "https://google.com/recaptcha/enterprise/bframe*"
          "https://www.google.com/recaptcha/enterprise/bframe*"
          "https://recaptcha.net/recaptcha/api2/bframe*"
          "https://www.recaptcha.net/recaptcha/api2/bframe*"
          "https://recaptcha.net/recaptcha/enterprise/bframe*"
          "https://www.recaptcha.net/recaptcha/enterprise/bframe*"
          "http://127.0.0.1/buster/setup?session=*"
        ];
        platforms = platforms.all;
      };
    };
    "c-c-search-extension" = buildMozillaXpiAddon {
      pname = "c-c-search-extension";
      version = "0.4.0";
      addonId = "{e737d9cb-82de-4f23-83c6-76f70a82229c}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4145773/c_c_search_extension-0.4.0.xpi";
      sha256 = "abafbcb454bb0270d4dafdc1a0bce7810eae06226e33e685df9d2592256932dc";
      meta = with lib;
      {
        homepage = "https://cpp.extension.sh";
        description = "The ultimate search extension for C/C++";
        mozPermissions = [ "storage" "unlimitedStorage" ];
        platforms = platforms.all;
      };
    };
    "caelestiafox" = buildMozillaXpiAddon {
      pname = "caelestiafox";
      version = "2.0";
      addonId = "caelestiafox@caelestia.org";
      url = "https://addons.mozilla.org/firefox/downloads/file/4514382/caelestiafox-2.0.xpi";
      sha256 = "3e545665b91e0c86a3e6cd053be412c2a0f936d7524af5d5676ec2fbf6fc5b17";
      meta = with lib;
      {
        description = "A Firefox theme for the Caelestia dotfiles.";
        license = licenses.gpl3;
        mozPermissions = [ "nativeMessaging" "theme" ];
        platforms = platforms.all;
      };
    };
    "canvasblocker" = buildMozillaXpiAddon {
      pname = "canvasblocker";
      version = "1.12";
      addonId = "CanvasBlocker@kkapsner.de";
      url = "https://addons.mozilla.org/firefox/downloads/file/4691016/canvasblocker-1.12.xpi";
      sha256 = "0698d92c4bd2d190b2f4025613bf4bd3dba40910d58ab4cf1b32f36637a244c9";
      meta = with lib;
      {
        homepage = "https://github.com/kkapsner/CanvasBlocker/";
        description = "Alters some JS APIs to prevent fingerprinting.";
        license = licenses.mpl20;
        mozPermissions = [
          "<all_urls>"
          "storage"
          "tabs"
          "webRequest"
          "webRequestBlocking"
          "contextualIdentities"
          "cookies"
          "privacy"
        ];
        platforms = platforms.all;
      };
    };
    "capital-one-eno" = buildMozillaXpiAddon {
      pname = "capital-one-eno";
      version = "6.1.0";
      addonId = "{4d5b7a5e-5232-9e45-97f4-f8e1ca2626e5}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5023429/capital_one_eno-6.1.0.xpi";
      sha256 = "e7a40761568e85e7b2588e49129d379c86906a37195350c8783e154fb5c73138";
      meta = with lib;
      {
        homepage = "https://www.capitalone.com/applications/eno/virtualnumbers/";
        description = "Shop more securely through your desktop browser with Eno®, your Capital One® assistant.\n\n\nTHE ENO BROWSER EXTENSION WILL BE DISCONTINUED ON SEPTEMBER 30, 2026";
        license = {
          shortName = "allrightsreserved";
          fullName = "All Rights Reserved";
          url = "https://en.wikipedia.org/w/index.php?title=All_rights_reserved&oldid=1101263186";
          free = false;
        };
        mozPermissions = [
          "activeTab"
          "tabs"
          "storage"
          "https://*/*"
          "http://*/*"
        ];
        platforms = platforms.all;
      };
    };
    "capture-print" = buildMozillaXpiAddon {
      pname = "capture-print";
      version = "0.2.1";
      addonId = "{146f1820-2b0d-49ef-acbf-d85a6986e10c}";
      url = "https://addons.mozilla.org/firefox/downloads/file/2222170/capture_print-0.2.1.xpi";
      sha256 = "b6b4dd9df712d0a1d5de683412a095b9836cf6763f7b75e86d03a91216091392";
      meta = with lib;
      {
        description = "This add-on lets you print a webpage's area easily.";
        license = licenses.mpl20;
        mozPermissions = [
          "menus"
          "activeTab"
          "<all_urls>"
          "clipboard"
          "notifications"
          "clipboardWrite"
        ];
        platforms = platforms.all;
      };
    };
    "cardpointers-x" = buildMozillaXpiAddon {
      pname = "cardpointers-x";
      version = "8.1.9";
      addonId = "firefox@cardpointers.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5433417/cardpointers_x-8.1.9.xpi";
      sha256 = "1128b82c859e790642cad51ff5e7895e22a7985f04f59b176e31852cadc76856";
      meta = with lib;
      {
        homepage = "https://cardpointers.com/";
        description = "Maximize your Amex/Chase offers, cashback and all of your credit card rewards on every site.";
        license = {
          shortName = "allrightsreserved";
          fullName = "All Rights Reserved";
          url = "https://en.wikipedia.org/w/index.php?title=All_rights_reserved&oldid=1101263186";
          free = false;
        };
        mozPermissions = [
          "storage"
          "unlimitedStorage"
          "activeTab"
          "scripting"
          "http://*/*"
          "https://*/*"
        ];
        platforms = platforms.all;
      };
    };
    "castkodi" = buildMozillaXpiAddon {
      pname = "castkodi";
      version = "7.20.0";
      addonId = "castkodi@regseb.github.io";
      url = "https://addons.mozilla.org/firefox/downloads/file/5157922/castkodi-7.20.0.xpi";
      sha256 = "809943604dc11286c5831b12940178326e9036c065efb4835c5630fe821651cb";
      meta = with lib;
      {
        homepage = "https://github.com/regseb/castkodi";
        description = "Cast videos and music from more than 50 sites (YouTube, Twitch, Vimeo, SoundCloud, torrents, …) to Kodi with context menu and remote control.";
        license = licenses.mit;
        mozPermissions = [
          "activeTab"
          "contextMenus"
          "notifications"
          "storage"
        ];
        platforms = platforms.all;
      };
    };
    "catppuccin-mocha-mauve" = buildMozillaXpiAddon {
      pname = "catppuccin-mocha-mauve";
      version = "2.0";
      addonId = "{76aabc99-c1a8-4c1e-832b-d4f2941d5a7a}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3990325/catppuccin_mocha_mauve_git-2.0.xpi";
      sha256 = "a5297355eed76d36eb0bbea20229d8aebeea225ebd3a91f75a4d343280087bbe";
      meta = with lib;
      {
        description = "🦊 Soothing pastel theme for Firefox (Official)";
        license = licenses.cc-by-30;
        mozPermissions = [];
        platforms = platforms.all;
      };
    };
    "catppuccin-web-file-icons" = buildMozillaXpiAddon {
      pname = "catppuccin-web-file-icons";
      version = "1.7.1";
      addonId = "{bbb880ce-43c9-47ae-b746-c3e0096c5b76}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5255034/catppuccin_web_file_icons-1.7.1.xpi";
      sha256 = "4fb22f3f0fda7793eb1b4cd2dfcd7457acde3d63fae78a03f0ab6fd285238653";
      meta = with lib;
      {
        homepage = "https://github.com/catppuccin/web-file-explorer-icons";
        description = "Soothing pastel icons for file explorers on the web!";
        license = licenses.mit;
        mozPermissions = [
          "storage"
          "contextMenus"
          "activeTab"
          "*://bitbucket.org/*"
          "*://codeberg.org/*"
          "*://git.sr.ht/*"
          "*://gitea.com/*"
          "*://github.com/*"
          "*://gitlab.com/*"
          "*://hg.sr.ht/*"
          "*://tangled.org/*"
        ];
        platforms = platforms.all;
      };
    };
    "censor-tracker" = buildMozillaXpiAddon {
      pname = "censor-tracker";
      version = "21.1.0";
      addonId = "{5d0d1f87-5991-42d3-98c3-54878ead1ed1}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5296701/censor_tracker-21.1.0.xpi";
      sha256 = "471bbf3b17c748dc2622ee411b3f4ae9c18094144564096e848a9800dc54b77f";
      meta = with lib;
      {
        homepage = "https://censortracker.org/en.html";
        description = "Censor Tracker bypasses internet restrictions with built-in or your own proxies, and warns you about sites that share your data with government agencies. No browsing history is collected.";
        license = licenses.mit;
        mozPermissions = [
          "<all_urls>"
          "webRequest"
          "webRequestBlocking"
          "alarms"
          "activeTab"
          "management"
          "notifications"
          "proxy"
          "storage"
          "tabs"
          "unlimitedStorage"
        ];
        platforms = platforms.all;
      };
    };
    "chameleon-ext" = buildMozillaXpiAddon {
      pname = "chameleon-ext";
      version = "0.22.89.1";
      addonId = "{3579f63b-d8ee-424f-bbb6-6d0ce3285e6a}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5180024/chameleon_ext-0.22.89.1.xpi";
      sha256 = "baf353ab6a07c2624740520a4fa538087a2ba5788b82f19018e3a2589671eaaa";
      meta = with lib;
      {
        homepage = "https://sereneblue.github.io/chameleon";
        description = "Spoof your browser profile. Includes a few privacy enhancing options.\n\nA WebExtension port of Random Agent Spoofer.";
        license = licenses.gpl3;
        mozPermissions = [
          "<all_urls>"
          "alarms"
          "contextMenus"
          "notifications"
          "storage"
          "tabs"
          "webRequest"
          "webRequestBlocking"
        ];
        platforms = platforms.all;
      };
    };
    "change-timezone-time-shift" = buildMozillaXpiAddon {
      pname = "change-timezone-time-shift";
      version = "0.1.9";
      addonId = "{acf99872-d701-4863-adc2-cdda1163aa34}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4702878/change_timezone_time_shift-0.1.9.xpi";
      sha256 = "5ffa95a50074c3a2720da4b46102480d42a89d45dd0d1a898b05cb34c2e8ab36";
      meta = with lib;
      {
        homepage = "https://mybrowseraddon.com/change-timezone.html";
        description = "Easily change your timezone to a desired value and protect your privacy.";
        license = licenses.mpl20;
        mozPermissions = [
          "storage"
          "scripting"
          "contextMenus"
          "webNavigation"
          "https://webbrowsertools.com/timezone*"
        ];
        platforms = platforms.all;
      };
    };
    "chatgptbox" = buildMozillaXpiAddon {
      pname = "chatgptbox";
      version = "2.7.2";
      addonId = "{b764208e-0a98-436d-a599-c1baa044f829}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5192858/chatgptbox-2.7.2.xpi";
      sha256 = "d846aaa35adc772edc397d63291808b80bd8b722adafd3526251fa7c79c66342";
      meta = with lib;
      {
        homepage = "https://github.com/josStorer/chatGPTBox";
        description = "This extension integrates ChatGPT into the browser deeply, and provides chat windows, search engines and commonly used websites integration, and selection tools.";
        license = licenses.mit;
        mozPermissions = [
          "cookies"
          "storage"
          "contextMenus"
          "unlimitedStorage"
          "tabs"
          "webRequest"
          "webRequestBlocking"
          "https://*.chatgpt.com/*"
          "https://*.openai.com/"
          "https://*.bing.com/"
          "wss://*.bing.com/*"
          "https://*.google.com/"
          "https://claude.ai/"
          "https://*.moonshot.cn/*"
          "<all_urls>"
          "https://*/*"
          "http://*/*"
          "file://*/*"
        ];
        platforms = platforms.all;
      };
    };
    "chessvision-ai" = buildMozillaXpiAddon {
      pname = "chessvision-ai";
      version = "3.8.2";
      addonId = "{ac1b5818-9b18-470f-91d8-c3a446e9cf87}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4756755/chessvision_ai_for_firefox-3.8.2.xpi";
      sha256 = "5b83fabb1a7a3570eca2dd6ac26aa28a137fa68601b6a035ab8a2b3015b095ba";
      meta = with lib;
      {
        homepage = "https://chessvision.ai/";
        description = "Analyze chess positions from any website, book, and video in Firefox";
        license = {
          shortName = "allrightsreserved";
          fullName = "All Rights Reserved";
          url = "https://en.wikipedia.org/w/index.php?title=All_rights_reserved&oldid=1101263186";
          free = false;
        };
        mozPermissions = [
          "activeTab"
          "storage"
          "scripting"
          "*://chessvision.ai/*"
          "*://*.chessvision.ai/*"
        ];
        platforms = platforms.all;
      };
    };
    "chrome-mask" = buildMozillaXpiAddon {
      pname = "chrome-mask";
      version = "11.0.0";
      addonId = "chrome-mask@overengineer.dev";
      url = "https://addons.mozilla.org/firefox/downloads/file/5226573/chrome_mask-11.0.0.xpi";
      sha256 = "3ea69dacc670bac715ebc365347bfc88e08aa350c3cc0a42b89d8829730d4413";
      meta = with lib;
      {
        homepage = "https://github.com/skyschub/chrome-mask";
        description = "Makes Firefox wear a mask to look like Chrome to websites that block Firefox otherwise.";
        license = licenses.mit;
        mozPermissions = [
          "storage"
          "tabs"
          "webRequest"
          "webRequestBlocking"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "clearcache" = buildMozillaXpiAddon {
      pname = "clearcache";
      version = "4.11";
      addonId = "clearcache@michel.de.almeida";
      url = "https://addons.mozilla.org/firefox/downloads/file/5332491/clearcache-4.11.xpi";
      sha256 = "98b8168d4e851bb2d57103fc2028beb355ab83e3d78c0f88469a7663d348c25f";
      meta = with lib;
      {
        homepage = "https://github.com/TenSoja/clear-cache";
        description = "Clear Firefox cache and selected browsing data with one click, the F9 key or the context menu. A green ✓ confirms each successful clear.";
        license = licenses.mpl20;
        mozPermissions = [
          "browsingData"
          "contextMenus"
          "notifications"
          "storage"
          "tabs"
        ];
        platforms = platforms.all;
      };
    };
    "clearurls" = buildMozillaXpiAddon {
      pname = "clearurls";
      version = "1.28.0";
      addonId = "{74145f27-f039-47ce-a470-a662b129930a}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5286652/clearurls-1.28.0.xpi";
      sha256 = "693601ba1f21c6940374f76acc2dd4bd3201869b0fe10ab1b927b593ee2508d1";
      meta = with lib;
      {
        homepage = "https://clearurls.xyz/";
        description = "Automatically removes tracking parameters from URLs";
        license = licenses.lgpl3;
        mozPermissions = [
          "<all_urls>"
          "webRequest"
          "webRequestBlocking"
          "storage"
          "unlimitedStorage"
          "contextMenus"
          "webNavigation"
          "tabs"
          "downloads"
          "*://*.google.com/*"
          "*://*.google.ad/*"
          "*://*.google.ae/*"
          "*://*.google.com.af/*"
          "*://*.google.com.ag/*"
          "*://*.google.com.ai/*"
          "*://*.google.al/*"
          "*://*.google.am/*"
          "*://*.google.co.ao/*"
          "*://*.google.com.ar/*"
          "*://*.google.as/*"
          "*://*.google.at/*"
          "*://*.google.com.au/*"
          "*://*.google.az/*"
          "*://*.google.ba/*"
          "*://*.google.com.bd/*"
          "*://*.google.be/*"
          "*://*.google.bf/*"
          "*://*.google.bg/*"
          "*://*.google.com.bh/*"
          "*://*.google.bi/*"
          "*://*.google.bj/*"
          "*://*.google.com.bn/*"
          "*://*.google.com.bo/*"
          "*://*.google.com.br/*"
          "*://*.google.bs/*"
          "*://*.google.bt/*"
          "*://*.google.co.bw/*"
          "*://*.google.by/*"
          "*://*.google.com.bz/*"
          "*://*.google.ca/*"
          "*://*.google.cd/*"
          "*://*.google.cf/*"
          "*://*.google.cg/*"
          "*://*.google.ch/*"
          "*://*.google.ci/*"
          "*://*.google.co.ck/*"
          "*://*.google.cl/*"
          "*://*.google.cm/*"
          "*://*.google.cn/*"
          "*://*.google.com.co/*"
          "*://*.google.co.cr/*"
          "*://*.google.com.cu/*"
          "*://*.google.cv/*"
          "*://*.google.com.cy/*"
          "*://*.google.cz/*"
          "*://*.google.de/*"
          "*://*.google.dj/*"
          "*://*.google.dk/*"
          "*://*.google.dm/*"
          "*://*.google.com.do/*"
          "*://*.google.dz/*"
          "*://*.google.com.ec/*"
          "*://*.google.ee/*"
          "*://*.google.com.eg/*"
          "*://*.google.es/*"
          "*://*.google.com.et/*"
          "*://*.google.fi/*"
          "*://*.google.com.fj/*"
          "*://*.google.fm/*"
          "*://*.google.fr/*"
          "*://*.google.ga/*"
          "*://*.google.ge/*"
          "*://*.google.gg/*"
          "*://*.google.com.gh/*"
          "*://*.google.com.gi/*"
          "*://*.google.gl/*"
          "*://*.google.gm/*"
          "*://*.google.gp/*"
          "*://*.google.gr/*"
          "*://*.google.com.gt/*"
          "*://*.google.gy/*"
          "*://*.google.com.hk/*"
          "*://*.google.hn/*"
          "*://*.google.hr/*"
          "*://*.google.ht/*"
          "*://*.google.hu/*"
          "*://*.google.co.id/*"
          "*://*.google.ie/*"
          "*://*.google.co.il/*"
          "*://*.google.im/*"
          "*://*.google.co.in/*"
          "*://*.google.iq/*"
          "*://*.google.is/*"
          "*://*.google.it/*"
          "*://*.google.je/*"
          "*://*.google.com.jm/*"
          "*://*.google.jo/*"
          "*://*.google.co.jp/*"
          "*://*.google.co.ke/*"
          "*://*.google.com.kh/*"
          "*://*.google.ki/*"
          "*://*.google.kg/*"
          "*://*.google.co.kr/*"
          "*://*.google.com.kw/*"
          "*://*.google.kz/*"
          "*://*.google.la/*"
          "*://*.google.com.lb/*"
          "*://*.google.li/*"
          "*://*.google.lk/*"
          "*://*.google.co.ls/*"
          "*://*.google.lt/*"
          "*://*.google.lu/*"
          "*://*.google.lv/*"
          "*://*.google.com.ly/*"
          "*://*.google.co.ma/*"
          "*://*.google.md/*"
          "*://*.google.me/*"
          "*://*.google.mg/*"
          "*://*.google.mk/*"
          "*://*.google.ml/*"
          "*://*.google.com.mm/*"
          "*://*.google.mn/*"
          "*://*.google.ms/*"
          "*://*.google.com.mt/*"
          "*://*.google.mu/*"
          "*://*.google.mv/*"
          "*://*.google.mw/*"
          "*://*.google.com.mx/*"
          "*://*.google.com.my/*"
          "*://*.google.co.mz/*"
          "*://*.google.com.na/*"
          "*://*.google.com.nf/*"
          "*://*.google.com.ng/*"
          "*://*.google.com.ni/*"
          "*://*.google.ne/*"
          "*://*.google.nl/*"
          "*://*.google.no/*"
          "*://*.google.com.np/*"
          "*://*.google.nr/*"
          "*://*.google.nu/*"
          "*://*.google.co.nz/*"
          "*://*.google.com.om/*"
          "*://*.google.com.pa/*"
          "*://*.google.com.pe/*"
          "*://*.google.com.pg/*"
          "*://*.google.com.ph/*"
          "*://*.google.com.pk/*"
          "*://*.google.pl/*"
          "*://*.google.pn/*"
          "*://*.google.com.pr/*"
          "*://*.google.ps/*"
          "*://*.google.pt/*"
          "*://*.google.com.py/*"
          "*://*.google.com.qa/*"
          "*://*.google.ro/*"
          "*://*.google.ru/*"
          "*://*.google.rw/*"
          "*://*.google.com.sa/*"
          "*://*.google.com.sb/*"
          "*://*.google.sc/*"
          "*://*.google.se/*"
          "*://*.google.com.sg/*"
          "*://*.google.sh/*"
          "*://*.google.si/*"
          "*://*.google.sk/*"
          "*://*.google.com.sl/*"
          "*://*.google.sn/*"
          "*://*.google.so/*"
          "*://*.google.sm/*"
          "*://*.google.sr/*"
          "*://*.google.st/*"
          "*://*.google.com.sv/*"
          "*://*.google.td/*"
          "*://*.google.tg/*"
          "*://*.google.co.th/*"
          "*://*.google.com.tj/*"
          "*://*.google.tk/*"
          "*://*.google.tl/*"
          "*://*.google.tm/*"
          "*://*.google.tn/*"
          "*://*.google.to/*"
          "*://*.google.com.tr/*"
          "*://*.google.tt/*"
          "*://*.google.com.tw/*"
          "*://*.google.co.tz/*"
          "*://*.google.com.ua/*"
          "*://*.google.co.ug/*"
          "*://*.google.co.uk/*"
          "*://*.google.com.uy/*"
          "*://*.google.co.uz/*"
          "*://*.google.com.vc/*"
          "*://*.google.co.ve/*"
          "*://*.google.vg/*"
          "*://*.google.co.vi/*"
          "*://*.google.com.vn/*"
          "*://*.google.vu/*"
          "*://*.google.ws/*"
          "*://*.google.rs/*"
          "*://*.google.co.za/*"
          "*://*.google.co.zm/*"
          "*://*.google.co.zw/*"
          "*://*.google.cat/*"
          "*://*.yandex.ru/*"
          "*://*.yandex.com/*"
          "*://*.ya.ru/*"
        ];
        platforms = platforms.all;
      };
    };
    "click-and-read" = buildMozillaXpiAddon {
      pname = "click-and-read";
      version = "4.9.2";
      addonId = "inist.users@gmail.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5408685/click_and_read-4.9.2.xpi";
      sha256 = "bbab883876400fbdf3da32208e8d8068e9304457485d8477fbdf6c5e7afabaec";
      meta = with lib;
      {
        homepage = "https://clickandread.inist.fr/";
        description = "Developed by the CNRS to facilitate access to documents, the extension scans the web page you visit for document identifiers (DOI, PMID, PII) and adds a link if the resource is available.";
        license = licenses.mpl20;
        mozPermissions = [
          "scripting"
          "storage"
          "webNavigation"
          "notifications"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "cliget" = buildMozillaXpiAddon {
      pname = "cliget";
      version = "2.1.0";
      addonId = "cliget@zaidabdulla.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/3707199/cliget-2.1.0.xpi";
      sha256 = "5277da8f3b051fc1c05742520eecd5be7ea445638161d2c86f546ba27246db61";
      meta = with lib;
      {
        homepage = "https://github.com/zaidka/cliget";
        description = "Download login-protected files from the command line using curl, wget or aria2.";
        license = licenses.mpl20;
        mozPermissions = [ "webRequest" "storage" "<all_urls>" ];
        platforms = platforms.all;
      };
    };
    "close-other-windows" = buildMozillaXpiAddon {
      pname = "close-other-windows";
      version = "0.2resigned1";
      addonId = "{fab4ea0f-e0d3-4bb4-9515-aea14d709f69}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4271965/close_other_windows-0.2resigned1.xpi";
      sha256 = "98428363daef4acafd983f37125c4c24f1f843c76e801b2fa5ca3a9f71a8db6a";
      meta = with lib;
      {
        description = "Adds a button to close all tabs in other windows which are not pinned";
        license = licenses.mit;
        mozPermissions = [];
        platforms = platforms.all;
      };
    };
    "close-tabs-shortcuts" = buildMozillaXpiAddon {
      pname = "close-tabs-shortcuts";
      version = "1.2.2";
      addonId = "{53fd9440-6db2-4d03-a21a-79735fe42160}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3574518/close_tabs_shortcuts-1.2.2.xpi";
      sha256 = "a71d331ccfd3a6408f408f0e0088e38795f369c62d10f54f62f4f0068a8ff2d9";
      meta = with lib;
      {
        description = "Adds keyboard shortcuts for closing all not active tabs, all to the left of the active one, all to the right";
        license = licenses.mpl20;
        mozPermissions = [ "tabs" ];
        platforms = platforms.all;
      };
    };
    "codecov" = buildMozillaXpiAddon {
      pname = "codecov";
      version = "0.7.0";
      addonId = "{f3924b0d-e29f-4593-b605-084b3d71ed9d}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4557234/codecov-0.7.0.xpi";
      sha256 = "c2659cb2282a697dff29bac84f1496578117f17cde28c9cbaceab818a419c988";
      meta = with lib;
      {
        homepage = "https://about.codecov.io";
        description = "Codecov Browser Extension\n\nadds Codecov coverage data and line annotations to public and private repositories on GitHub.";
        license = licenses.asl20;
        mozPermissions = [
          "storage"
          "scripting"
          "activeTab"
          "*://github.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "commafeed" = buildMozillaXpiAddon {
      pname = "commafeed";
      version = "3.3.2";
      addonId = "firefox@commafeed.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/4126587/commafeed-3.3.2.xpi";
      sha256 = "44ce246de1cd163891c6ddb42e0c1f2b50e4451d023821293795c8c9e695465e";
      meta = with lib;
      {
        description = "The extension will show an action next to the address bar with the count of your unread articles.\nClicking the button will either:\n\n-   show CommaFeed in a popup\n-   open CommaFeed in a new tab\n-   open next unread article in a new tab";
        license = licenses.mpl20;
        mozPermissions = [ "storage" "alarms" "*://*/*" ];
        platforms = platforms.all;
      };
    };
    "competitive-companion" = buildMozillaXpiAddon {
      pname = "competitive-companion";
      version = "2.65.0";
      addonId = "{74e326aa-c645-4495-9287-b6febc5565a7}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4873032/competitive_companion-2.65.0.xpi";
      sha256 = "e7a2d800b0ef058cd3d59caf5f2efd966b3cde1f310b1d8f549ea96ec0eaf314";
      meta = with lib;
      {
        homepage = "https://github.com/jmerle/competitive-companion";
        description = "Parses competitive programming problems and sends them to various tools like CP Editor and CPH.";
        license = licenses.mit;
        mozPermissions = [ "activeTab" "contextMenus" "storage" "scripting" ];
        platforms = platforms.all;
      };
    };
    "conex" = buildMozillaXpiAddon {
      pname = "conex";
      version = "0.9.8resigned1";
      addonId = "{ec9d70ea-0229-49c0-bbf7-0df9bbccde35}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4272819/conex-0.9.8resigned1.xpi";
      sha256 = "4b1f0eab09dea1aada9069be1c79996ac32d905614e489994e29de55f0762c88";
      meta = with lib;
      {
        homepage = "https://github.com/kesselborn/conex#conex";
        description = "TabGroups married with Tab Containers and bookmark  &amp; history search";
        license = licenses.mpl20;
        mozPermissions = [
          "<all_urls>"
          "contextualIdentities"
          "cookies"
          "menus"
          "storage"
          "tabs"
          "webNavigation"
          "webRequest"
          "webRequestBlocking"
        ];
        platforms = platforms.all;
      };
    };
    "consent-o-matic" = buildMozillaXpiAddon {
      pname = "consent-o-matic";
      version = "1.1.5";
      addonId = "gdpr@cavi.au.dk";
      url = "https://addons.mozilla.org/firefox/downloads/file/4515369/consent_o_matic-1.1.5.xpi";
      sha256 = "a2119abc329638d6e7af1ab4e5548a348465e02eec11de08dee0af84919923dc";
      meta = with lib;
      {
        homepage = "https://consentomatic.au.dk/";
        description = "Automatic handling of GDPR consent forms";
        license = licenses.mit;
        mozPermissions = [ "activeTab" "tabs" "storage" "<all_urls>" ];
        platforms = platforms.all;
      };
    };
    "container-colors" = buildMozillaXpiAddon {
      pname = "container-colors";
      version = "1.2";
      addonId = "{10ea07a8-8914-45e4-abd2-f85e962f3117}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3907316/container_colors-1.2.xpi";
      sha256 = "6bb9c3c22f3a72baf8b670b4639558968e2e88546856360ef9158e34cbe4b884";
      meta = with lib;
      {
        description = "Change theme colour based on your container color";
        license = licenses.mpl20;
        mozPermissions = [
          "cookies"
          "storage"
          "theme"
          "contextualIdentities"
          "<all_urls>"
          "tabs"
        ];
        platforms = platforms.all;
      };
    };
    "container-proxy" = buildMozillaXpiAddon {
      pname = "container-proxy";
      version = "0.1.22";
      addonId = "contaner-proxy@bekh-ivanov.me";
      url = "https://addons.mozilla.org/firefox/downloads/file/3865750/container_proxy-0.1.22.xpi";
      sha256 = "d1b82cecf0c2a136085a380540698cd6bcc43d7348364454da687d3d49cb2e21";
      meta = with lib;
      {
        homepage = "https://github.com/bekh6ex/firefox-container-proxy";
        description = "Allows Firefox user assign different proxies to be used in different containers";
        license = licenses.bsd2;
        mozPermissions = [
          "<all_urls>"
          "webRequest"
          "webRequestBlocking"
          "storage"
          "contextualIdentities"
          "cookies"
          "proxy"
        ];
        platforms = platforms.all;
      };
    };
    "container-tab-groups" = buildMozillaXpiAddon {
      pname = "container-tab-groups";
      version = "12.0.0.200";
      addonId = "tab-array@menhera.org";
      url = "https://addons.mozilla.org/firefox/downloads/file/5243183/container_tab_groups-12.0.0.200.xpi";
      sha256 = "6a0f5df7fcfd0cbbc07b2306a292aea23d9a624e58c98cc24bc56269b5053495";
      meta = with lib;
      {
        homepage = "https://github.com/menhera-org/TabArray";
        description = "Chrome-like tab groups using private and isolated containers: The ultimate tab manager and groups for Firefox.";
        license = licenses.gpl3;
        mozPermissions = [
          "tabs"
          "tabHide"
          "<all_urls>"
          "cookies"
          "contextualIdentities"
          "menus"
          "menus.overrideContext"
          "storage"
          "browserSettings"
          "privacy"
          "webRequest"
          "webRequestBlocking"
          "sessions"
          "browsingData"
          "theme"
          "alarms"
          "proxy"
          "publicSuffix"
          "tabGroups"
        ];
        platforms = platforms.all;
      };
    };
    "container-tabs-sidebar" = buildMozillaXpiAddon {
      pname = "container-tabs-sidebar";
      version = "1.2.0";
      addonId = "containertabssidebar@maciekmm.net";
      url = "https://addons.mozilla.org/firefox/downloads/file/4248024/container_tabs_sidebar-1.2.0.xpi";
      sha256 = "03a4b63c9283be40d29ddc41aefc169afd90d6188cba15dbbd01ed80db606bc1";
      meta = with lib;
      {
        homepage = "https://github.com/maciekmm/container-tabs-sidebar";
        description = "Show tabs in a sidebar grouped by privacy containers.";
        license = licenses.mpl20;
        mozPermissions = [
          "tabs"
          "contextualIdentities"
          "cookies"
          "menus"
          "menus.overrideContext"
          "storage"
          "sessions"
        ];
        platforms = platforms.all;
      };
    };
    "containerise" = buildMozillaXpiAddon {
      pname = "containerise";
      version = "3.9.0";
      addonId = "containerise@kinte.sh";
      url = "https://addons.mozilla.org/firefox/downloads/file/3724805/containerise-3.9.0.xpi";
      sha256 = "bf511aa160512c5ece421d472977973d92e1609a248020e708561382aa10d1e5";
      meta = with lib;
      {
        homepage = "https://github.com/kintesh/containerise";
        description = "Automatically open websites in a dedicated container. Simply add rules to map domain or subdomain to your container.";
        license = licenses.mit;
        mozPermissions = [
          "contextualIdentities"
          "cookies"
          "tabs"
          "webRequest"
          "webRequestBlocking"
          "storage"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "control-panel-for-twitter" = buildMozillaXpiAddon {
      pname = "control-panel-for-twitter";
      version = "4.99.10";
      addonId = "{5cce4ab5-3d47-41b9-af5e-8203eea05245}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5470978/control_panel_for_twitter-4.99.10.xpi";
      sha256 = "bfeaaf67e22d35f08d66873f652066a93c24a3d48fa186a288bcc3208fcadce1";
      meta = with lib;
      {
        homepage = "https://soitis.dev/control-panel-for-twitter";
        description = "Gives you more control over Twitter and adds missing features and UI improvements";
        license = licenses.mit;
        mozPermissions = [
          "storage"
          "https://twitter.com/*"
          "https://x.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "control-panel-for-youtube" = buildMozillaXpiAddon {
      pname = "control-panel-for-youtube";
      version = "1.44.0";
      addonId = "control-panel-for-youtube@jbscript.dev";
      url = "https://addons.mozilla.org/firefox/downloads/file/5500969/control_panel_for_youtube-1.44.0.xpi";
      sha256 = "b96a93749f1ab60eaa0213db1e5095ed28a19d8b4dd61b2cea0e937f8c4d18d6";
      meta = with lib;
      {
        homepage = "https://soitis.dev/control-panel-for-youtube";
        description = "Gives you more control over YouTube by adding missing options and UI improvements";
        license = {
          shortName = "allrightsreserved";
          fullName = "All Rights Reserved";
          url = "https://en.wikipedia.org/w/index.php?title=All_rights_reserved&oldid=1101263186";
          free = false;
        };
        mozPermissions = [
          "storage"
          "https://www.youtube.com/*"
          "https://m.youtube.com/*"
          "https://www.youtube.com/embed/*"
          "https://www.youtube-nocookie.com/embed/*"
        ];
        platforms = platforms.all;
      };
    };
    "cookie-autodelete" = buildMozillaXpiAddon {
      pname = "cookie-autodelete";
      version = "3.8.2";
      addonId = "CookieAutoDelete@kennydo.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/4040738/cookie_autodelete-3.8.2.xpi";
      sha256 = "b02438aa5df2a79eb743da1b629b80d8c48114c9d030abb5538b591754e30f74";
      meta = with lib;
      {
        homepage = "https://github.com/Cookie-AutoDelete/Cookie-AutoDelete";
        description = "Control your cookies! This WebExtension is inspired by Self Destructing Cookies. When a tab closes, any cookies not being used are automatically deleted. Keep the ones you trust (forever/until restart) while deleting the rest. Containers Supported";
        license = licenses.mit;
        mozPermissions = [
          "activeTab"
          "alarms"
          "browsingData"
          "contextMenus"
          "contextualIdentities"
          "cookies"
          "notifications"
          "storage"
          "tabs"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "cookie-editor" = buildMozillaXpiAddon {
      pname = "cookie-editor";
      version = "1.13.0";
      addonId = "{c3c10168-4186-445c-9c5b-63f12b8e2c87}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4241002/cookie_editor-1.13.0.xpi";
      sha256 = "3d6fd83a8343dfa5e4461d83c2856264fb74b36b1c165305168d013f4831dbb0";
      meta = with lib;
      {
        homepage = "https://cookie-editor.com/";
        description = "Cookie-Editor lets you efficiently create, edit and delete a cookie for the current tab. Perfect for developing, quickly testing or even manually managing your cookies for your privacy.";
        license = licenses.gpl3;
        mozPermissions = [ "cookies" "tabs" "storage" "devtools" ];
        platforms = platforms.all;
      };
    };
    "cookie-quick-manager" = buildMozillaXpiAddon {
      pname = "cookie-quick-manager";
      version = "0.5rc2";
      addonId = "{60f82f00-9ad5-4de5-b31c-b16a47c51558}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3343599/cookie_quick_manager-0.5rc2.xpi";
      sha256 = "b826e443438c880b3998e42e099d0e1949ff51489c788b50193b92ef80426c6e";
      meta = with lib;
      {
        homepage = "https://github.com/ysard/cookie-quick-manager";
        description = "An addon to manage cookies (view, search, create, edit, remove, backup, restore, protect from deletion and much more). Firefox 57+ is supported.";
        license = licenses.gpl3;
        mozPermissions = [
          "cookies"
          "<all_urls>"
          "activeTab"
          "storage"
          "browsingData"
          "contextualIdentities"
          "privacy"
        ];
        platforms = platforms.all;
      };
    };
    "cookies-txt" = buildMozillaXpiAddon {
      pname = "cookies-txt";
      version = "1.0";
      addonId = "{12cf650b-1822-40aa-bff0-996df6948878}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4624727/cookies_txt-1.0.xpi";
      sha256 = "5277a747488f2bbe657e83f8266eb7f7d3c30aeb886be53b9de87766f2053406";
      meta = with lib;
      {
        description = "Exports all cookies to a Netscape HTTP Cookie File, as used by curl, wget, and youtube-dl, among others.";
        license = licenses.gpl3;
        mozPermissions = [
          "cookies"
          "downloads"
          "contextualIdentities"
          "<all_urls>"
          "tabs"
          "clipboardWrite"
        ];
        platforms = platforms.all;
      };
    };
    "copy-as-markdown" = buildMozillaXpiAddon {
      pname = "copy-as-markdown";
      version = "3.8.0";
      addonId = "jid1-tfBgelm3d4bLkQ@jetpack";
      url = "https://addons.mozilla.org/firefox/downloads/file/5111258/copy_as_markdown-3.8.0.xpi";
      sha256 = "63ad4f490664275a6e4b6c87fdab04f68453b9e0c5559661c0032967c72d2b0d";
      meta = with lib;
      {
        homepage = "https://github.com/yorkxin/copy-as-markdown";
        description = "Copy Links, Tabs &amp; Images as Markdown via right clicks.";
        license = licenses.mit;
        mozPermissions = [
          "activeTab"
          "alarms"
          "contextMenus"
          "clipboardWrite"
          "scripting"
          "storage"
        ];
        platforms = platforms.all;
      };
    };
    "copy-as-org-mode" = buildMozillaXpiAddon {
      pname = "copy-as-org-mode";
      version = "0.2.0";
      addonId = "{59e590fc-6635-45fe-89c7-af637eb4b9c0}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3939068/copy_as_org_mode-0.2.0.xpi";
      sha256 = "dcd02dbd1a753928b82e772055a0532421f94bb40ae23b0606e6e91117909cce";
      meta = with lib;
      {
        homepage = "https://github.com/kuanyui/copy-as-org-mode";
        description = "Copy selection or link of current page as Org-mode format text!";
        license = licenses.mpl20;
        mozPermissions = [
          "activeTab"
          "clipboardWrite"
          "menus"
          "storage"
          "notifications"
        ];
        platforms = platforms.all;
      };
    };
    "copy-link-text" = buildMozillaXpiAddon {
      pname = "copy-link-text";
      version = "1.7.2";
      addonId = "{b144be59-6bdc-41e0-9141-9f8d00373d93}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5047270/copy_link_text_webextension-1.7.2.xpi";
      sha256 = "8c598c9893997a521fe1c2fb8cd80c237af12c10addcbcecd0c5f8409e14aacf";
      meta = with lib;
      {
        homepage = "https://github.com/def00111/copy-link-text";
        description = "Copy the text of the link.";
        license = licenses.mpl20;
        mozPermissions = [
          "alarms"
          "clipboardWrite"
          "menus"
          "notifications"
          "scripting"
        ];
        platforms = platforms.all;
      };
    };
    "copy-link-to-highlight" = buildMozillaXpiAddon {
      pname = "copy-link-to-highlight";
      version = "1.0";
      addonId = "copy-link-highlight@example.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/4577403/copy_link_to_highlight-1.0.xpi";
      sha256 = "45179857b0d4d83ac18dd3438c92790f47b2f9be39f331e83778da7d80a1fe9c";
      meta = with lib;
      {
        description = "Create a shareable link from any selected text on a webpage—just highlight, copy, and share!";
        license = licenses.mpl20;
        mozPermissions = [
          "contextMenus"
          "clipboardWrite"
          "activeTab"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "copy-plaintext" = buildMozillaXpiAddon {
      pname = "copy-plaintext";
      version = "1.15";
      addonId = "copyplaintext@eros.man";
      url = "https://addons.mozilla.org/firefox/downloads/file/4143512/copy_plaintext-1.15.xpi";
      sha256 = "1863531625d18b1fc6bd5ddabf2ac3229fa6dcb18a34f97b37223172ae530df7";
      meta = with lib;
      {
        description = "Copy Plain Text without any formatting";
        license = licenses.mpl20;
        mozPermissions = [
          "activeTab"
          "clipboardRead"
          "clipboardWrite"
          "menus"
          "notifications"
          "storage"
        ];
        platforms = platforms.all;
      };
    };
    "copy-selected-links" = buildMozillaXpiAddon {
      pname = "copy-selected-links";
      version = "2.4.1";
      addonId = "jid1-vs5odTmtIydjMg@jetpack";
      url = "https://addons.mozilla.org/firefox/downloads/file/3860788/copy_selected_links-2.4.1.xpi";
      sha256 = "f32e2a30518dfcf72cfd39eda5015c85795d694c09b9d29ed0c62f67ed8768e1";
      meta = with lib;
      {
        homepage = "https://gitlab.com/Marnes/webextensions";
        description = "Right-click selected text to copy the URL of any links it contains.";
        license = licenses.mpl20;
        mozPermissions = [
          "notifications"
          "contextMenus"
          "storage"
          "activeTab"
        ];
        platforms = platforms.all;
      };
    };
    "copy-selected-tabs-to-clipboard" = buildMozillaXpiAddon {
      pname = "copy-selected-tabs-to-clipboard";
      version = "1.7.2";
      addonId = "copy-selected-tabs-to-clipboard@piro.sakura.ne.jp";
      url = "https://addons.mozilla.org/firefox/downloads/file/4900455/copy_selected_tabs_to_clipboar-1.7.2.xpi";
      sha256 = "721f6fd07b8e5b4f25bc7f6a3c46424418ff5fd9618ad4753045e41785160d89";
      meta = with lib;
      {
        description = "Provides ability to copy title and URL of selected tabs to the clipboard.";
        license = licenses.mpl20;
        mozPermissions = [
          "activeTab"
          "clipboardWrite"
          "contextualIdentities"
          "cookies"
          "menus"
          "notifications"
          "storage"
          "tabs"
          "tabGroups"
        ];
        platforms = platforms.all;
      };
    };
    "copy-selection-as-markdown" = buildMozillaXpiAddon {
      pname = "copy-selection-as-markdown";
      version = "0.23.1";
      addonId = "{db9a72da-7bc5-4805-bcea-da3cb1a15316}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4953617/copy_selection_as_markdown-0.23.1.xpi";
      sha256 = "3fb0a8c9bb2ab6a1cbdfc0ad4886926114c1e134100d739a191b1743dc7bfec0";
      meta = with lib;
      {
        homepage = "https://github.com/0x6b/copy-selection-as-markdown";
        description = "Copy title, URL, and selection as Markdown.";
        license = licenses.mit;
        mozPermissions = [
          "activeTab"
          "clipboardWrite"
          "contextMenus"
          "storage"
          "scripting"
        ];
        platforms = platforms.all;
      };
    };
    "copy-with-anchor" = buildMozillaXpiAddon {
      pname = "copy-with-anchor";
      version = "2.0.1";
      addonId = "jid1-grAPHQfoBoWMdA@jetpack";
      url = "https://addons.mozilla.org/firefox/downloads/file/4107168/copy_with_anchor-2.0.1.xpi";
      sha256 = "60090e96c9c8d29234f84a3901fbc4381d668854f22eef48b99979fad7965568";
      meta = with lib;
      {
        description = "Firefox extension that allows to right click an element and copy the page URL with the element's ID appended as an anchor. Useful if you want to keep a link to specific section of a webpage.";
        license = licenses.mpl20;
        mozPermissions = [ "contextMenus" "clipboardWrite" "<all_urls>" ];
        platforms = platforms.all;
      };
    };
    "copywebtables" = buildMozillaXpiAddon {
      pname = "copywebtables";
      version = "0.1.1";
      addonId = "{292b92dc-b295-45e6-add6-a5ce6911a544}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3958866/copywebtables-0.1.1.xpi";
      sha256 = "5606074ebc94ef45cf7454565d25e0cfae6e25dd74bbbf3db1c803cbba86c39e";
      meta = with lib;
      {
        homepage = "https://github.com/nirantak/copytables";
        description = "Select table cells, rows and columns with your mouse or from a context menu. Copy as rich text, HTML, CSV and TSV";
        license = licenses.mit;
        mozPermissions = [
          "clipboardRead"
          "clipboardWrite"
          "contextMenus"
          "webNavigation"
          "storage"
          "*://*/*"
          "file://*/*"
        ];
        platforms = platforms.all;
      };
    };
    "csgo-trader-steam-trading" = buildMozillaXpiAddon {
      pname = "csgo-trader-steam-trading";
      version = "3.8.1";
      addonId = "{988dd4f5-e8d5-49bf-a766-ff75b0e19fe2}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5313632/csgo_trader_steam_trading-3.8.1.xpi";
      sha256 = "bf25a28ca12fb55338b4a0155629f42caca7b842afa592f4301c213115150ed3";
      meta = with lib;
      {
        homepage = "https://csgotrader.app/";
        description = "Extension to help with CS2 trading, trade-lock countdown, in-browser inspect, doppler phases, prices, float values, etc";
        license = licenses.gpl3;
        mozPermissions = [
          "storage"
          "notifications"
          "alarms"
          "unlimitedStorage"
          "cookies"
          "*://steamcommunity.com/*/inventory"
          "*://steamcommunity.com/*/inventory/*"
          "*://steamcommunity.com/tradeoffer/*"
          "*://steamcommunity.com/*/tradeoffers*"
          "*://steamcommunity.com/market/listings/*"
          "*://steamcommunity.com/id/*/*"
          "*://steamcommunity.com/id/*"
          "*://steamcommunity.com/profiles/*/*"
          "*://steamcommunity.com/profiles/*"
          "*://steamcommunity.com/groups/*"
          "*://steamcommunity.com/sharedfiles/filedetails/*"
          "*://steamcommunity.com/chat/*"
          "*://steamcommunity.com/dev/apikey*"
          "*://steamcommunity.com/dev/registerkey*"
          "*://steamcommunity.com/dev/revokekey*"
          "*://steamcommunity.com/groups/*/discussions/*"
          "*://steamcommunity.com/app/*/discussions/*"
          "*://steamcommunity.com/app/*/tradingforum/*"
          "*://steamcommunity.com/app/*/eventcomments/*"
          "*://steamcommunity.com/openid/login*"
          "*://steamcommunity.com/id/*/friends*"
          "*://steamcommunity.com/profiles/*/friends*"
          "*://steamcommunity.com/market/"
          "*://steamcommunity.com/market"
          "*://steamcommunity.com/market/search*"
          "*://steamcommunity.com/id/*/inventoryhistory*"
          "*://steamcommunity.com/id/*/tradehistory*"
          "*://csgotraders.net/mytrades*"
          "*://csgotraders.net/*"
        ];
        platforms = platforms.all;
      };
    };
    "csgofloat" = buildMozillaXpiAddon {
      pname = "csgofloat";
      version = "5.19.4";
      addonId = "{194d0dc6-7ada-41c6-88b8-95d7636fe43c}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5323766/csgofloat-5.19.4.xpi";
      sha256 = "0f83565b10b694e4e136362e99637811193a6350417fa227c08599b260be71e7";
      meta = with lib;
      {
        homepage = "https://csgofloat.com";
        description = "Shows the float value, paint seed, and screenshots of Counter-Strike (CS:GO &amp; CS2) items on the Steam Market or Inventories";
        license = licenses.mit;
        mozPermissions = [
          "storage"
          "scripting"
          "alarms"
          "declarativeNetRequestWithHostAccess"
          "cookies"
          "*://*.steamcommunity.com/market/listings/730/*"
          "*://*.steamcommunity.com/id/*/tradehistory*"
          "*://*.steamcommunity.com/profiles/*/tradehistory*"
          "*://*.steamcommunity.com/id/*/inventory*"
          "*://*.steamcommunity.com/profiles/*/inventory*"
          "*://*.steamcommunity.com/tradeoffer/*"
          "*://*.steamcommunity.com/*/tradeoffers/*"
          "*://*.steamcommunity.com/id/*"
          "*://*.steamcommunity.com/profiles/*"
          "*://*.csfloat.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "cssviewer-quantum" = buildMozillaXpiAddon {
      pname = "cssviewer-quantum";
      version = "1.2resigned1";
      addonId = "CSSViewer@quantum";
      url = "https://addons.mozilla.org/firefox/downloads/file/4275453/cssviewer_quantum-1.2resigned1.xpi";
      sha256 = "62eb243533215e4205fbdbadd6fe67fed1964d3a9b07bbc022aa9e6f02e11fa5";
      meta = with lib;
      {
        homepage = "https://github.com/mohsenkhanpour/CSSViewer";
        description = "A simple yet powerful CSS property viewer. For Firefox Quantum";
        license = licenses.mpl20;
        mozPermissions = [
          "tabs"
          "http://*/*"
          "https://*/*"
          "file://*/*"
          "contextMenus"
        ];
        platforms = platforms.all;
      };
    };
    "ctrl-number-to-switch-tabs" = buildMozillaXpiAddon {
      pname = "ctrl-number-to-switch-tabs";
      version = "1.0.2";
      addonId = "{84601290-bec9-494a-b11c-1baa897a9683}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4192880/ctrl_number_to_switch_tabs-1.0.2.xpi";
      sha256 = "777d01ddedaf027436f4651814cfe94658552ee311beec745753633401550a68";
      meta = with lib;
      {
        homepage = "https://github.com/AbigailBuccaneer/firefox-ctrlnumber";
        description = "Adds keyboard shortcut Ctrl+1 to switch to the first tab, Ctrl+2 to switch to the second, and so on. Ctrl+9 switches to the last tab.";
        license = licenses.mit;
        mozPermissions = [];
        platforms = platforms.all;
      };
    };
    "custom-new-tab-page" = buildMozillaXpiAddon {
      pname = "custom-new-tab-page";
      version = "1.0.0";
      addonId = "custom-new-tab-page@mint.as";
      url = "https://addons.mozilla.org/firefox/downloads/file/3669474/custom_new_tab_page-1.0.0.xpi";
      sha256 = "0b9181b0af51628f1c8e4f0c28bf1f342b1e0d1e5de05c1e7aaab3bb474f4814";
      meta = with lib;
      {
        homepage = "https://github.com/methodgrab/firefox-custom-new-tab-page";
        description = "Specify a custom URL to be shown when opening a new tab, **without changing the address bar content**.";
        license = licenses.isc;
        mozPermissions = [ "storage" ];
        platforms = platforms.all;
      };
    };
    "custom-tab-title-from-file" = buildMozillaXpiAddon {
      pname = "custom-tab-title-from-file";
      version = "2.1.1";
      addonId = "custom-title-from-file@beathagenlocher.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5066820/custom_tab_title_from_file-2.1.1.xpi";
      sha256 = "7e84beea71ada91a5a23dae5786de4f4e7689a61cde05448154686ba1ebe2862";
      meta = with lib;
      {
        description = "Firefox web extension to change the title of any tab depending on regular expressions applied to the tab address URL";
        license = licenses.mpl20;
        mozPermissions = [ "<all_urls>" "tabs" "storage" ];
        platforms = platforms.all;
      };
    };
    "cyberfeeder" = buildMozillaXpiAddon {
      pname = "cyberfeeder";
      version = "5.3.3";
      addonId = "{fa19efb8-df2c-4f6a-ae08-6796a25ccdd6}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4965161/cyberfeeder-5.3.3.xpi";
      sha256 = "fa554a751a5aa60164e4c1761389fba5e594650f3cdfdec7150ec7828b2c13d7";
      meta = with lib;
      {
        description = "UI/UX improvements for jinteki.net.";
        license = licenses.mit;
        mozPermissions = [
          "scripting"
          "activeTab"
          "storage"
          "downloads"
          "https://*.jinteki.net/*"
        ];
        platforms = platforms.all;
      };
    };
    "d004c62a8aed4f3b8ddd" = buildMozillaXpiAddon {
      pname = "d004c62a8aed4f3b8ddd";
      version = "1.6.2";
      addonId = "re-start@refact0r.dev";
      url = "https://addons.mozilla.org/firefox/downloads/file/4977858/d004c62a8aed4f3b8ddd-1.6.2.xpi";
      sha256 = "53da197fe3265f23df244ecddf92a3721aff2792c2dca750564a7c3624ef29ac";
      meta = with lib;
      {
        homepage = "https://github.com/refact0r/re-start";
        description = "a tui-style startpage/new tab page.";
        license = licenses.mit;
        mozPermissions = [];
        platforms = platforms.all;
      };
    };
    "danish-dictionary" = buildMozillaXpiAddon {
      pname = "danish-dictionary";
      version = "2.9";
      addonId = "danish@dictionaries.addons.mozilla.org";
      url = "https://addons.mozilla.org/firefox/downloads/file/4489588/dansk_ordbog-2.9.xpi";
      sha256 = "880da26ac82e00bca036ca4e3997940ec8e57d437e8b3814d077e41008f2cdf2";
      meta = with lib;
      {
        homepage = "https://mozilladanmark.dk/stavekontrol/";
        description = "Danish dictionary for Firefox, Thunderbird and other Mozilla products.";
        license = {
          shortName = "allrightsreserved";
          fullName = "All Rights Reserved";
          url = "https://en.wikipedia.org/w/index.php?title=All_rights_reserved&oldid=1101263186";
          free = false;
        };
        mozPermissions = [];
        platforms = platforms.all;
      };
    };
    "danish-language-pack" = buildMozillaXpiAddon {
      pname = "danish-language-pack";
      version = "162.0.20261224.190828";
      addonId = "langpack-da@firefox.mozilla.org";
      url = "https://addons.mozilla.org/firefox/downloads/file/5465034/dansk_da_language_pack-162.0.20261224.190828.xpi";
      sha256 = "4d9c744f509710e527fb46572d43dbd45bc14baa2e680abf47cf35a0fcba4e95";
      meta = with lib;
      {
        description = "Firefox Language Pack for Dansk (da) – Danish";
        license = licenses.mpl20;
        mozPermissions = [];
        platforms = platforms.all;
      };
    };
    "dark-background-light-text" = buildMozillaXpiAddon {
      pname = "dark-background-light-text";
      version = "0.7.8";
      addonId = "jid1-QoFqdK4qzUfGWQ@jetpack";
      url = "https://addons.mozilla.org/firefox/downloads/file/5441267/dark_background_light_text-0.7.8.xpi";
      sha256 = "46dc4989c70b3b818fb06f910fb532fdf132c081a9d15f1611d1f8a6e5fea97f";
      meta = with lib;
      {
        homepage = "https://github.com/m-khvoinitsky/dark-background-light-text-extension";
        description = "Make every web page (or just the pages you want) display light text on dark backgrounds. All color variations are fully customizable.";
        license = licenses.mpl20;
        mozPermissions = [
          "<all_urls>"
          "tabs"
          "storage"
          "browserSettings"
          "publicSuffix"
          "webRequest"
          "webRequestBlocking"
        ];
        platforms = platforms.all;
      };
    };
    "dark-mode-webextension" = buildMozillaXpiAddon {
      pname = "dark-mode-webextension";
      version = "0.6.0";
      addonId = "{174b2d58-b983-4501-ab4b-07e71203cb43}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5454755/dark_mode_webextension-0.6.0.xpi";
      sha256 = "94aafb729597bca96e53d1a58a69c392469f78e2f647d7e523c1b2081b87e432";
      meta = with lib;
      {
        homepage = "https://mybrowseraddon.com/dark-mode.html";
        description = "A global dark theme for the web";
        license = licenses.mpl20;
        mozPermissions = [ "storage" "contextMenus" "<all_urls>" ];
        platforms = platforms.all;
      };
    };
    "dark-mode-website-switcher" = buildMozillaXpiAddon {
      pname = "dark-mode-website-switcher";
      version = "2.0";
      addonId = "dark-mode-website-switcher@rugk.github.io";
      url = "https://addons.mozilla.org/firefox/downloads/file/3878543/dark_mode_website_switcher-2.0.xpi";
      sha256 = "be18aeadee3248fa1e2866eac7011f8008311f82f0456fd4fcb796511218a16e";
      meta = with lib;
      {
        homepage = "https://github.com/rugk/website-dark-mode-switcher";
        description = "Adjusts the website's color scheme, so that all websites are dark by default, if they have a special design for that. It makes websites look dark even with a light system style.";
        license = licenses.mit;
        mozPermissions = [ "storage" "browserSettings" ];
        platforms = platforms.all;
      };
    };
    "dark-scroll-for-tweetdeck" = buildMozillaXpiAddon {
      pname = "dark-scroll-for-tweetdeck";
      version = "2.0.0";
      addonId = "{759d3eb8-baf1-49e0-938b-0f963fdac3ae}";
      url = "https://addons.mozilla.org/firefox/downloads/file/1754743/dark_scroll_for_tweetdeck-2.0.0.xpi";
      sha256 = "e0f4e625eda09e9c8300ef650373d5a582a8c77c18eba572aa39d0bd8e3eb596";
      meta = with lib;
      {
        description = "Makes the scrollbars on TweetDeck and other sites dark in Firefox. This should be done by the site itself, not by an addon :(\n\nImage based on Scroll by Juan Pablo Bravo, CL https://thenounproject.com/term/scroll/18607/";
        license = licenses.lgpl3;
        mozPermissions = [ "activeTab" "<all_urls>" ];
        platforms = platforms.all;
      };
    };
    "darkcloud" = buildMozillaXpiAddon {
      pname = "darkcloud";
      version = "1.6.6";
      addonId = "{534c6d6e-de02-417d-a38e-4007d33914b6}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4333468/darkcloud-1.6.6.xpi";
      sha256 = "f1960e87c73b73fed40a943f9a078e9077d90818fd683f7bddab826d37153334";
      meta = with lib;
      {
        homepage = "http://acroma.rf.gd/darkcloud";
        description = "Changes soundcloud.com to a dark theme.";
        license = licenses.mpl20;
        mozPermissions = [ "*://*.soundcloud.com/*" ];
        platforms = platforms.all;
      };
    };
    "darkreader" = buildMozillaXpiAddon {
      pname = "darkreader";
      version = "4.9.138";
      addonId = "addon@darkreader.org";
      url = "https://addons.mozilla.org/firefox/downloads/file/5448875/darkreader-4.9.138.xpi";
      sha256 = "a0dc9c656e3de2bdc1a99353bf7c0c4108b4d1ad2bee63d82b3af801e8c24394";
      meta = with lib;
      {
        homepage = "https://darkreader.org/";
        description = "Dark mode for every website. Take care of your eyes, use dark theme for night and daily browsing.";
        license = licenses.mit;
        mozPermissions = [
          "alarms"
          "contextMenus"
          "storage"
          "tabs"
          "theme"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "dashlane" = buildMozillaXpiAddon {
      pname = "dashlane";
      version = "6.2651.2";
      addonId = "jetpack-extension@dashlane.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5415764/dashlane-6.2651.2.xpi";
      sha256 = "cbd352fa9b4cbac002ff13e35694f3c689e49d6f0f0c74b19f12c06d2daae857";
      meta = with lib;
      {
        homepage = "https://www.dashlane.com";
        description = "Dashlane makes the internet easier. Save all your passwords, fill forms fast, and keep your data accessible and safe.";
        license = {
          shortName = "dashlane";
          fullName = "Dashlane Terms of Service";
          url = "https://www.dashlane.com/terms";
          free = false;
        };
        mozPermissions = [
          "http://*/*"
          "https://*/*"
          "contextMenus"
          "cookies"
          "idle"
          "privacy"
          "storage"
          "tabs"
          "unlimitedStorage"
          "scripting"
          "webRequest"
          "webRequestBlocking"
          "http://bankinvest.dk/umbraco/login*"
          "https://bankinvest.dk/umbraco/login*"
          "https://check.dashlane.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "dearrow" = buildMozillaXpiAddon {
      pname = "dearrow";
      version = "2.3.13";
      addonId = "deArrow@ajay.app";
      url = "https://addons.mozilla.org/firefox/downloads/file/5462731/dearrow-2.3.13.xpi";
      sha256 = "9617bb63a9e61136857cdc28cc74982d87db2147d8934092656224ac487ecf08";
      meta = with lib;
      {
        homepage = "https://dearrow.ajay.app";
        description = "Crowdsourcing titles and thumbnails to be descriptive and not sensational";
        license = licenses.lgpl3;
        mozPermissions = [
          "storage"
          "unlimitedStorage"
          "alarms"
          "https://sponsor.ajay.app/*"
          "https://dearrow-thumb.ajay.app/*"
          "https://*.googlevideo.com/*"
          "https://*.youtube.com/*"
          "https://www.youtube-nocookie.com/embed/*"
          "scripting"
          "https://dearrow.ajay.app/*"
        ];
        platforms = platforms.all;
      };
    };
    "decentraleyes" = buildMozillaXpiAddon {
      pname = "decentraleyes";
      version = "3.0.3";
      addonId = "jid1-BoFifL9Vbdl2zQ@jetpack";
      url = "https://addons.mozilla.org/firefox/downloads/file/5366947/decentraleyes-3.0.3.xpi";
      sha256 = "08e61692f6efa3cbaa786c87f47e3c0633ccc68b8bc36999ae2dc77545bacca0";
      meta = with lib;
      {
        homepage = "https://decentraleyes.org";
        description = "Protects you against tracking through \"free\", centralized, content delivery. It prevents a lot of requests from reaching networks like Google Hosted Libraries, and serves local files to keep sites from breaking. Complements regular content blockers.";
        license = licenses.mpl20;
        mozPermissions = [
          "privacy"
          "webNavigation"
          "webRequestBlocking"
          "webRequest"
          "unlimitedStorage"
          "storage"
          "tabs"
        ];
        platforms = platforms.all;
      };
    };
    "detach-tab" = buildMozillaXpiAddon {
      pname = "detach-tab";
      version = "2.0.4";
      addonId = "claymont@mail.com_detach-tab";
      url = "https://addons.mozilla.org/firefox/downloads/file/3738954/detach_tab-2.0.4.xpi";
      sha256 = "c7f2e8afe695010a740d5505e8abf5a628de67796ad54d879546a0b7008fa80d";
      meta = with lib;
      {
        homepage = "https://github.com/Claymont/detach-tab";
        description = "Detach and Reattach tab with customizable keyboard shortcuts.";
        license = licenses.mpl20;
        mozPermissions = [ "tabs" ];
        platforms = platforms.all;
      };
    };
    "deutsch-de-language-pack" = buildMozillaXpiAddon {
      pname = "deutsch-de-language-pack";
      version = "162.0.20261224.190828";
      addonId = "langpack-de@firefox.mozilla.org";
      url = "https://addons.mozilla.org/firefox/downloads/file/5465033/deutsch_de_language_pack-162.0.20261224.190828.xpi";
      sha256 = "d4b3b5faf4b06414defaeb35bdb2d5d3e247d72a2fcc38f4691c1fa493bd8324";
      meta = with lib;
      {
        description = "Firefox Language Pack for Deutsch (de) – German";
        license = licenses.mpl20;
        mozPermissions = [];
        platforms = platforms.all;
      };
    };
    "df-youtube" = buildMozillaXpiAddon {
      pname = "df-youtube";
      version = "1.13.504";
      addonId = "dfyoutube@example.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/3449086/df_youtube-1.13.504.xpi";
      sha256 = "5b10ae345c2fe1151bb760313738b9b3860a781bbc54276e95cfedba65f2cdf3";
      meta = with lib;
      {
        description = "Allow yourself to focus while using YouTube for work, recreation or education.  Disable autoplay, remove sidebar, hide feed, comments, and more.";
        license = licenses.mpl20;
        mozPermissions = [
          "https://api.mailgun.net/*"
          "storage"
          "tabs"
          "notifications"
          "https://www.youtube.com/*"
          "https://www.youtube.com/?*"
          "https://www.youtube.com/watch*"
        ];
        platforms = platforms.all;
      };
    };
    "dictionaries" = buildMozillaXpiAddon {
      pname = "dictionaries";
      version = "10.1.2";
      addonId = "revir.qing@gmail.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5398126/dictionaries-10.1.2.xpi";
      sha256 = "f7d72bea5fce2ad32f3783d9ae4ac1a1dbf34305631550f7045eef0eb0aa1c60";
      meta = with lib;
      {
        homepage = "https://dictionariez.pnl.dev";
        description = "Build your vocabulary with a customizable popup dictionary extension that supports double-click lookups in 20+ languages, 1000+ dictionaries, text to speech, flashcards creation and study,  text translation and Anki export.";
        license = licenses.gpl2;
        mozPermissions = [
          "activeTab"
          "tabs"
          "storage"
          "contextMenus"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "dictionary-german" = buildMozillaXpiAddon {
      pname = "dictionary-german";
      version = "2.1";
      addonId = "de-DE@dictionaries.addons.mozilla.org";
      url = "https://addons.mozilla.org/firefox/downloads/file/4034565/dictionary_german-2.1.xpi";
      sha256 = "00ef6eb3c10171a87fb22ab6e516846678b73c56ae828cc19d11e32e43b8457a";
      meta = with lib;
      {
        description = "German Dictionary (new Orthography) for spellchecking in Firefox";
        license = licenses.lgpl21;
        mozPermissions = [];
        platforms = platforms.all;
      };
    };
    "dictionary-spanish" = buildMozillaXpiAddon {
      pname = "dictionary-spanish";
      version = "3.2.9";
      addonId = "es-es@dictionaries.addons.mozilla.org";
      url = "https://addons.mozilla.org/firefox/downloads/file/4413333/diccionario_de_espanol_espana-3.2.9.xpi";
      sha256 = "83a8f9117d7224728507d90990a7dfecd84a05aa55f9dd8ccc1bc199a163e739";
      meta = with lib;
      {
        homepage = "http://www.proyectonave.es/productos/extensiones/diccionario-es-ES";
        description = "Spanish/Spain Dictionary";
        license = licenses.mpl20;
        mozPermissions = [];
        platforms = platforms.all;
      };
    };
    "disable-facebook-news-feed" = buildMozillaXpiAddon {
      pname = "disable-facebook-news-feed";
      version = "3.3";
      addonId = "{85cd2b5d-b3bd-4037-8335-ced996a95092}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4015709/disable_facebook_news_feed-3.3.xpi";
      sha256 = "8706de4ac241ff223ab9983b22c5805fcc8afb8477e574d9f873065fa72d4dbb";
      meta = with lib;
      {
        description = "Removes News Feed from Facebook. Saves hours of scrolling.";
        license = licenses.mpl20;
        mozPermissions = [ "*://*.facebook.com/*" ];
        platforms = platforms.all;
      };
    };
    "disable-javascript" = buildMozillaXpiAddon {
      pname = "disable-javascript";
      version = "2.3.2resigned1";
      addonId = "{41f9e51d-35e4-4b29-af66-422ff81c8b41}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4273529/disable_javascript-2.3.2resigned1.xpi";
      sha256 = "3fe160035a3bcafbf3acb11e9d672e7ce022afc21444ec66b0eb99f72dd40466";
      meta = with lib;
      {
        homepage = "https://github.com/dpacassi/disable-javascript";
        description = "Adds the ability to disable JavaScript for specific sites or specific tabs.\nYou can customize the default JS state (on or off), the disable behavior (by domain or by tab) and much more.";
        license = licenses.mit;
        mozPermissions = [
          "<all_urls>"
          "activeTab"
          "storage"
          "tabs"
          "webRequest"
          "webRequestBlocking"
          "menus"
          "contextMenus"
        ];
        platforms = platforms.all;
      };
    };
    "disconnect" = buildMozillaXpiAddon {
      pname = "disconnect";
      version = "20.3.1.2";
      addonId = "2.0@disconnect.me";
      url = "https://addons.mozilla.org/firefox/downloads/file/4240055/disconnect-20.3.1.2.xpi";
      sha256 = "5fe7ac089f9de8a10520813b527e76d95248aba8c8414e2dc2c359c505ca3b31";
      meta = with lib;
      {
        homepage = "https://disconnect.me/";
        description = "Block the trackers that feed AI-powered attacks. Disconnect stops thousands of hidden trackers across advertising, analytics, social, and fingerprinting, making pages load up to 44% faster. Trusted to help protect 350M+ users.";
        license = licenses.gpl3;
        mozPermissions = [
          "tabs"
          "webNavigation"
          "webRequest"
          "webRequestBlocking"
          "http://*/*"
          "https://*/*"
        ];
        platforms = platforms.all;
      };
    };
    "display-_anchors" = buildMozillaXpiAddon {
      pname = "display-_anchors";
      version = "1.4resigned1";
      addonId = "display-anchors@robwu.nl";
      url = "https://addons.mozilla.org/firefox/downloads/file/4271984/display__anchors-1.4resigned1.xpi";
      sha256 = "5028274d94e887319937d4dcdeb3a06d21746523ac5e104fb4775eb22d943c60";
      meta = with lib;
      {
        homepage = "https://github.com/Rob--W/display-anchors";
        description = "Displays anchors for all content in the current web page without breaking the layout.";
        license = licenses.mit;
        mozPermissions = [
          "storage"
          "notifications"
          "contextMenus"
          "activeTab"
        ];
        platforms = platforms.all;
      };
    };
    "dizionario-italiano" = buildMozillaXpiAddon {
      pname = "dizionario-italiano";
      version = "5.2";
      addonId = "it-IT@dictionaries.addons.mozilla.org";
      url = "https://addons.mozilla.org/firefox/downloads/file/4812244/dizionario_italiano-5.2.xpi";
      sha256 = "223def795b58f233c70ff440b765b249eac99d47d4ea752f5f732c42c6be889e";
      meta = with lib;
      {
        homepage = "https://github.com/flodolo/dizionario-it";
        description = "Add support for Italian to spellchecking";
        license = licenses.gpl3;
        mozPermissions = [];
        platforms = platforms.all;
      };
    };
    "docsafterdark" = buildMozillaXpiAddon {
      pname = "docsafterdark";
      version = "2.0.4";
      addonId = "{e8ffc3db-2875-4c7f-af38-d03e7f7f8ab9}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4707556/docsafterdark-2.0.4.xpi";
      sha256 = "ce97a36ef5f707a08624cdcdbc38d6823c8991f41eb56bde0630b61569624b33";
      meta = with lib;
      {
        homepage = "https://docsafterdark.com/";
        description = "Beyond dark mode for Google Docs";
        license = licenses.mpl20;
        mozPermissions = [
          "storage"
          "activeTab"
          "*://docs.google.com/document/*"
        ];
        platforms = platforms.all;
      };
    };
    "don-t-fuck-with-paste" = buildMozillaXpiAddon {
      pname = "don-t-fuck-with-paste";
      version = "2.7";
      addonId = "DontFuckWithPaste@raim.ist";
      url = "https://addons.mozilla.org/firefox/downloads/file/3630212/don_t_fuck_with_paste-2.7.xpi";
      sha256 = "ef17dcef7e2034a25982a106e54d19e24c9f226434a396a808195ef0de021a40";
      meta = with lib;
      {
        homepage = "https://github.com/aaronraimist/DontFuckWithPaste";
        description = "This add-on stops websites from blocking copy and paste for password fields and other input fields.";
        license = licenses.mit;
        mozPermissions = [ "storage" "tabs" "<all_urls>" ];
        platforms = platforms.all;
      };
    };
    "dont-track-me-google1" = buildMozillaXpiAddon {
      pname = "dont-track-me-google1";
      version = "4.30";
      addonId = "dont-track-me-google@robwu.nl";
      url = "https://addons.mozilla.org/firefox/downloads/file/4998037/dont_track_me_google1-4.30.xpi";
      sha256 = "311a46a2f96a020cc2c5b1550cb2e41e0fb8308bdf6e72929a8e19be4a1371e9";
      meta = with lib;
      {
        homepage = "https://github.com/Rob--W/dont-track-me-google";
        description = "Removes the annoying link-conversion at Google Search / maps / ...";
        license = licenses.mit;
        mozPermissions = [
          "storage"
          "webRequest"
          "*://*.google.com/*"
          "*://*.google.ad/*"
          "*://*.google.ae/*"
          "*://*.google.com.af/*"
          "*://*.google.com.ag/*"
          "*://*.google.com.ai/*"
          "*://*.google.al/*"
          "*://*.google.am/*"
          "*://*.google.co.ao/*"
          "*://*.google.com.ar/*"
          "*://*.google.as/*"
          "*://*.google.at/*"
          "*://*.google.com.au/*"
          "*://*.google.az/*"
          "*://*.google.ba/*"
          "*://*.google.com.bd/*"
          "*://*.google.be/*"
          "*://*.google.bf/*"
          "*://*.google.bg/*"
          "*://*.google.com.bh/*"
          "*://*.google.bi/*"
          "*://*.google.bj/*"
          "*://*.google.com.bn/*"
          "*://*.google.com.bo/*"
          "*://*.google.com.br/*"
          "*://*.google.bs/*"
          "*://*.google.bt/*"
          "*://*.google.co.bw/*"
          "*://*.google.by/*"
          "*://*.google.com.bz/*"
          "*://*.google.ca/*"
          "*://*.google.cd/*"
          "*://*.google.cf/*"
          "*://*.google.cg/*"
          "*://*.google.ch/*"
          "*://*.google.ci/*"
          "*://*.google.co.ck/*"
          "*://*.google.cl/*"
          "*://*.google.cm/*"
          "*://*.google.cn/*"
          "*://*.google.com.co/*"
          "*://*.google.co.cr/*"
          "*://*.google.com.cu/*"
          "*://*.google.cv/*"
          "*://*.google.com.cy/*"
          "*://*.google.cz/*"
          "*://*.google.de/*"
          "*://*.google.dj/*"
          "*://*.google.dk/*"
          "*://*.google.dm/*"
          "*://*.google.com.do/*"
          "*://*.google.dz/*"
          "*://*.google.com.ec/*"
          "*://*.google.ee/*"
          "*://*.google.com.eg/*"
          "*://*.google.es/*"
          "*://*.google.com.et/*"
          "*://*.google.fi/*"
          "*://*.google.com.fj/*"
          "*://*.google.fm/*"
          "*://*.google.fr/*"
          "*://*.google.ga/*"
          "*://*.google.ge/*"
          "*://*.google.gg/*"
          "*://*.google.com.gh/*"
          "*://*.google.com.gi/*"
          "*://*.google.gl/*"
          "*://*.google.gm/*"
          "*://*.google.gp/*"
          "*://*.google.gr/*"
          "*://*.google.com.gt/*"
          "*://*.google.gy/*"
          "*://*.google.com.hk/*"
          "*://*.google.hn/*"
          "*://*.google.hr/*"
          "*://*.google.ht/*"
          "*://*.google.hu/*"
          "*://*.google.co.id/*"
          "*://*.google.ie/*"
          "*://*.google.co.il/*"
          "*://*.google.im/*"
          "*://*.google.co.in/*"
          "*://*.google.iq/*"
          "*://*.google.is/*"
          "*://*.google.it/*"
          "*://*.google.je/*"
          "*://*.google.com.jm/*"
          "*://*.google.jo/*"
          "*://*.google.co.jp/*"
          "*://*.google.co.ke/*"
          "*://*.google.com.kh/*"
          "*://*.google.ki/*"
          "*://*.google.kg/*"
          "*://*.google.co.kr/*"
          "*://*.google.com.kw/*"
          "*://*.google.kz/*"
          "*://*.google.la/*"
          "*://*.google.com.lb/*"
          "*://*.google.li/*"
          "*://*.google.lk/*"
          "*://*.google.co.ls/*"
          "*://*.google.lt/*"
          "*://*.google.lu/*"
          "*://*.google.lv/*"
          "*://*.google.com.ly/*"
          "*://*.google.co.ma/*"
          "*://*.google.md/*"
          "*://*.google.me/*"
          "*://*.google.mg/*"
          "*://*.google.mk/*"
          "*://*.google.ml/*"
          "*://*.google.com.mm/*"
          "*://*.google.mn/*"
          "*://*.google.ms/*"
          "*://*.google.com.mt/*"
          "*://*.google.mu/*"
          "*://*.google.mv/*"
          "*://*.google.mw/*"
          "*://*.google.com.mx/*"
          "*://*.google.com.my/*"
          "*://*.google.co.mz/*"
          "*://*.google.com.na/*"
          "*://*.google.com.nf/*"
          "*://*.google.com.ng/*"
          "*://*.google.com.ni/*"
          "*://*.google.ne/*"
          "*://*.google.nl/*"
          "*://*.google.no/*"
          "*://*.google.com.np/*"
          "*://*.google.nr/*"
          "*://*.google.nu/*"
          "*://*.google.co.nz/*"
          "*://*.google.com.om/*"
          "*://*.google.com.pa/*"
          "*://*.google.com.pe/*"
          "*://*.google.com.pg/*"
          "*://*.google.com.ph/*"
          "*://*.google.com.pk/*"
          "*://*.google.pl/*"
          "*://*.google.pn/*"
          "*://*.google.com.pr/*"
          "*://*.google.ps/*"
          "*://*.google.pt/*"
          "*://*.google.com.py/*"
          "*://*.google.com.qa/*"
          "*://*.google.ro/*"
          "*://*.google.ru/*"
          "*://*.google.rw/*"
          "*://*.google.com.sa/*"
          "*://*.google.com.sb/*"
          "*://*.google.sc/*"
          "*://*.google.se/*"
          "*://*.google.com.sg/*"
          "*://*.google.sh/*"
          "*://*.google.si/*"
          "*://*.google.sk/*"
          "*://*.google.com.sl/*"
          "*://*.google.sn/*"
          "*://*.google.so/*"
          "*://*.google.sm/*"
          "*://*.google.sr/*"
          "*://*.google.st/*"
          "*://*.google.com.sv/*"
          "*://*.google.td/*"
          "*://*.google.tg/*"
          "*://*.google.co.th/*"
          "*://*.google.com.tj/*"
          "*://*.google.tk/*"
          "*://*.google.tl/*"
          "*://*.google.tm/*"
          "*://*.google.tn/*"
          "*://*.google.to/*"
          "*://*.google.com.tr/*"
          "*://*.google.tt/*"
          "*://*.google.com.tw/*"
          "*://*.google.co.tz/*"
          "*://*.google.com.ua/*"
          "*://*.google.co.ug/*"
          "*://*.google.co.uk/*"
          "*://*.google.com.uy/*"
          "*://*.google.co.uz/*"
          "*://*.google.com.vc/*"
          "*://*.google.co.ve/*"
          "*://*.google.vg/*"
          "*://*.google.co.vi/*"
          "*://*.google.com.vn/*"
          "*://*.google.vu/*"
          "*://*.google.ws/*"
          "*://*.google.rs/*"
          "*://*.google.co.za/*"
          "*://*.google.co.zm/*"
          "*://*.google.co.zw/*"
          "*://*.google.cat/*"
          "*://*.google.ng/*"
        ];
        platforms = platforms.all;
      };
    };
    "download-with-jdownloader" = buildMozillaXpiAddon {
      pname = "download-with-jdownloader";
      version = "0.3.9";
      addonId = "{03e07985-30b0-4ae0-8b3e-0c7519b9bdf6}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4896431/download_with_jdownloader-0.3.9.xpi";
      sha256 = "d4f2744967d9c01afb1216b5bdc8c1a07bccfdd314a0bd636e26716b377d8f39";
      meta = with lib;
      {
        homepage = "https://webextension.org/listing/download-with.html?from=jdownloader";
        description = "when activated, interrupts the built-in download manager to direct links to JDownloader";
        license = licenses.mpl20;
        mozPermissions = [
          "storage"
          "nativeMessaging"
          "notifications"
          "downloads"
          "contextMenus"
          "activeTab"
          "scripting"
        ];
        platforms = platforms.all;
      };
    };
    "downthemall" = buildMozillaXpiAddon {
      pname = "downthemall";
      version = "4.16.1";
      addonId = "{DDC359D1-844A-42a7-9AA1-88A850A938A8}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5133532/downthemall-4.16.1.xpi";
      sha256 = "c5249ec3e5441b5a7c6515762d612c720d2b835e517cdc93dd2a00b257f2f456";
      meta = with lib;
      {
        homepage = "https://www.downthemall.org/";
        description = "The Mass Downloader for your browser";
        license = licenses.gpl2;
        mozPermissions = [
          "<all_urls>"
          "contextMenus"
          "downloads"
          "downloads.open"
          "history"
          "menus"
          "notifications"
          "sessions"
          "storage"
          "tabs"
          "theme"
          "webNavigation"
        ];
        platforms = platforms.all;
      };
    };
    "dracula-dark-colorscheme" = buildMozillaXpiAddon {
      pname = "dracula-dark-colorscheme";
      version = "1.11";
      addonId = "{b743f56d-1cc1-4048-8ba6-f9c2ab7aa54d}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4408557/dracula_dark_colorscheme-1.11.xpi";
      sha256 = "111b1c2bc773fb0af562c2c859343e59d8a90d1a446119697f880d1771253e59";
      meta = with lib;
      {
        homepage = "https://draculatheme.com/firefox";
        description = "Official Dracula theme for firefox.";
        license = licenses.cc-by-nc-sa-30;
        mozPermissions = [];
        platforms = platforms.all;
      };
    };
    "dualsub" = buildMozillaXpiAddon {
      pname = "dualsub";
      version = "2.73.2";
      addonId = "{104db41e-43f7-4484-bda8-a59536364925}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5237180/dualsub-2.73.2.xpi";
      sha256 = "bd46a2eb3d861e11aba67fe2d59c0d171c3dfa2944fb355f0fe4cbd252a7798e";
      meta = with lib;
      {
        homepage = "https://www.dualsub.xyz/en/";
        description = "Translate and display dual subtitles on YouTube and other video websites.";
        license = {
          shortName = "allrightsreserved";
          fullName = "All Rights Reserved";
          url = "https://en.wikipedia.org/w/index.php?title=All_rights_reserved&oldid=1101263186";
          free = false;
        };
        mozPermissions = [
          "storage"
          "https://www.youtube.com/*"
          "https://m.youtube.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "duckduckgo-privacy-essentials" = buildMozillaXpiAddon {
      pname = "duckduckgo-privacy-essentials";
      version = "2026.12.4";
      addonId = "jid1-ZAdIEUB7XOzOJw@jetpack";
      url = "https://addons.mozilla.org/firefox/downloads/file/5352129/duckduckgo_for_firefox-2026.12.4.xpi";
      sha256 = "74fb5d8cde45467d2b84211725ecbe864f69f868f131131d14868f34fe9e0a2a";
      meta = with lib;
      {
        homepage = "https://duckduckgo.com/app";
        description = "⚡Protects your data. Private search with optional AI, private browsing, and ad blocking.";
        license = licenses.asl20;
        mozPermissions = [
          "contextMenus"
          "webRequest"
          "webRequestBlocking"
          "*://*/*"
          "webNavigation"
          "activeTab"
          "tabs"
          "storage"
          "<all_urls>"
          "alarms"
        ];
        platforms = platforms.all;
      };
    };
    "earth-view-from-google" = buildMozillaXpiAddon {
      pname = "earth-view-from-google";
      version = "2.18.8resigned1";
      addonId = "{44ec79ad-72a9-471d-962d-49e7e5501d97}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4272651/earth_view_from_google-2.18.8resigned1.xpi";
      sha256 = "5af6c059c80a0f61405c1cb75987bbb0c3f8f7a79d29ebebdaf9ab478fcc722c";
      meta = with lib;
      {
        homepage = "https://earthview.withgoogle.com/";
        description = "Experience a beautiful image from Google Earth every time you open a new tab.";
        license = licenses.asl20;
        mozPermissions = [ "https://www.gstatic.com/prettyearth/*" ];
        platforms = platforms.all;
      };
    };
    "easy-container-shortcuts" = buildMozillaXpiAddon {
      pname = "easy-container-shortcuts";
      version = "1.8.0";
      addonId = "firefox.container-shortcuts@strategery.io";
      url = "https://addons.mozilla.org/firefox/downloads/file/4710923/easy_container_shortcuts-1.8.0.xpi";
      sha256 = "acdfe15f9a93f5cd0e1000f3af67006e187f239903b642528f5ea875e2ff6c79";
      meta = with lib;
      {
        homepage = "https://github.com/gsomoza/firefox-easy-container-shortcuts";
        description = "Easy keyboard shortcuts to open new tabs and windows on different containers";
        license = licenses.bsd2;
        mozPermissions = [ "tabs" "contextualIdentities" "cookies" ];
        platforms = platforms.all;
      };
    };
    "ebates" = buildMozillaXpiAddon {
      pname = "ebates";
      version = "26.16.0";
      addonId = "{35d6291e-1d4b-f9b4-c52f-77e6410d1326}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5015694/ebates-26.16.0.xpi";
      sha256 = "25895489c73f74371915ea8a6af9b728a54b83a9897d834d52e240ca0f5d80b1";
      meta = with lib;
      {
        homepage = "https://www.rakuten.com";
        description = "Start shopping smarter with Cash Back and coupons. By clicking Add to Firefox you agree to the Rakuten Extension Terms and Conditions";
        license = licenses.mpl20;
        mozPermissions = [
          "tabs"
          "webNavigation"
          "webRequest"
          "storage"
          "cookies"
          "alarms"
          "scripting"
          "<all_urls>"
          "https://*.rakuten.com/*"
          "https://*.rakuten.co.uk/*"
        ];
        platforms = platforms.all;
      };
    };
    "ebates-express-cash-back" = buildMozillaXpiAddon {
      pname = "ebates-express-cash-back";
      version = "7.8.1";
      addonId = "ebatesca@ebates.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/3952935/ebates_express_cash_back-7.8.1.xpi";
      sha256 = "7d0b79886ea02e3b97ae3734978f300e514c11e94946a5681ab7a9d98147d713";
      meta = with lib;
      {
        homepage = "https://www.rakuten.ca/";
        description = "Always forgetting Cash Back?\nLet us help. Shop like you normally would at your favourite stores and we’ll alert you when Cash Back is available. Trust us, you’ll never forget Cash Back again!";
        license = licenses.mpl11;
        mozPermissions = [
          "cookies"
          "tabs"
          "webNavigation"
          "webRequest"
          "storage"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "ecosia" = buildMozillaXpiAddon {
      pname = "ecosia";
      version = "6.5.3";
      addonId = "{d04b0b40-3dab-4f0b-97a6-04ec3eddbfb0}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5364969/ecosia_the_green_search-6.5.3.xpi";
      sha256 = "e3a12551daef00fdbcd2a0d7ae67ca41ae4337eb2bb450af759cdccb3647bb82";
      meta = with lib;
      {
        homepage = "http://www.ecosia.org";
        description = "This extension adds Ecosia.org as the default search engine to your browser — it’s completely free!";
        license = licenses.mpl20;
        mozPermissions = [ "storage" "contextMenus" "*://*.ecosia.org/*" ];
        platforms = platforms.all;
      };
    };
    "edit-with-emacs" = buildMozillaXpiAddon {
      pname = "edit-with-emacs";
      version = "1.16";
      addonId = "{8dd384e7-fc9e-4b6a-a744-497edc3408c3}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3708541/edit_with_emacs1-1.16.xpi";
      sha256 = "f670a66c37e139f3d40fe963b0e9d77d4f84ac92e02f1f97434480a23cb85b94";
      meta = with lib;
      {
        homepage = "https://github.com/stsquad/emacs_chrome";
        description = "Allow user to edit web-page textareas with Emacs (and other editors).";
        license = licenses.gpl3;
        mozPermissions = [
          "tabs"
          "contextMenus"
          "notifications"
          "http://penguin.linux.test/edit/*"
          "http://127.0.0.1/edit/*"
          "clipboardRead"
          "http://*/*"
          "https://*/*"
          "file://*/*"
        ];
        platforms = platforms.all;
      };
    };
    "elasticvue" = buildMozillaXpiAddon {
      pname = "elasticvue";
      version = "2.0.2";
      addonId = "{2879bc11-6e9e-4d73-82c9-1ed8b78df296}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5413095/elasticvue-2.0.2.xpi";
      sha256 = "301f915e37964f53c5e2511f200a5efd49d58a9d56256d598f02dfc03192e8c7";
      meta = with lib;
      {
        homepage = "https://elasticvue.com/";
        description = "Elasticvue is a free and simple elasticsearch gui for your browser";
        mozPermissions = [ "http://*/*" "https://*/*" ];
        platforms = platforms.all;
      };
    };
    "enhanced-github" = buildMozillaXpiAddon {
      pname = "enhanced-github";
      version = "6.1.0";
      addonId = "{72bd91c9-3dc5-40a8-9b10-dec633c0873f}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4297236/enhanced_github-6.1.0.xpi";
      sha256 = "8ebf2ff7602e1747f3cc329e7c99acf7348d019ec456e5639d9d90af0b7afec3";
      meta = with lib;
      {
        homepage = "https://github.com/softvar/enhanced-github";
        description = "Display repo size, size of each file, download link and option to copy file contents";
        license = licenses.mit;
        mozPermissions = [
          "storage"
          "webRequest"
          "webNavigation"
          "*://*.github.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "enhanced-h264ify" = buildMozillaXpiAddon {
      pname = "enhanced-h264ify";
      version = "2.2.1";
      addonId = "{9a41dee2-b924-4161-a971-7fb35c053a4a}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4295701/enhanced_h264ify-2.2.1.xpi";
      sha256 = "68bf0cd6b2c26de24f263eb76848886665423b73c3f055633dcdbde51d2a35a9";
      meta = with lib;
      {
        homepage = "https://github.com/alextrv/enhanced-h264ify";
        description = "Choose what video codec YouTube should play for you";
        license = licenses.mit;
        mozPermissions = [
          "storage"
          "*://*.youtube.com/*"
          "*://*.youtube-nocookie.com/*"
          "*://*.youtu.be/*"
        ];
        platforms = platforms.all;
      };
    };
    "enhancer-for-nebula" = buildMozillaXpiAddon {
      pname = "enhancer-for-nebula";
      version = "1.8.2";
      addonId = "nebula-enhancer@piber.at";
      url = "https://addons.mozilla.org/firefox/downloads/file/5481403/enhancer_for_nebula-1.8.2.xpi";
      sha256 = "83ad760897e78a84b3a945a724b60a6062796e4961ca10a76ea2b3815759b96d";
      meta = with lib;
      {
        homepage = "https://github.com/cpiber/NebulaEnhance#readme";
        description = "Enhancer for Nebula. Adds quality of life features to the nebula player.";
        license = licenses.mpl20;
        mozPermissions = [
          "storage"
          "*://content.api.nebula.app/*"
          "*://*.nebula.tv/*"
          "*://*.nebula.app/*"
          "*://*.youtube.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "enhancer-for-youtube" = buildMozillaXpiAddon {
      pname = "enhancer-for-youtube";
      version = "2.0.136.1";
      addonId = "enhancerforyoutube@maximerf.addons.mozilla.org";
      url = "https://addons.mozilla.org/firefox/downloads/file/5455482/enhancer_for_youtube-2.0.136.1.xpi";
      sha256 = "1f64a68e3e3d576f82c2f01a7c1f100efab71941de5e92cfaf424cef475969f6";
      meta = with lib;
      {
        homepage = "https://www.mrfdev.com/enhancer-for-youtube";
        description = "Take control of YouTube and boost your user experience!";
        license = {
          shortName = "enhancer-for-youtube";
          fullName = "Custom License for Enhancer for YouTube™";
          url = "https://addons.mozilla.org/en-US/firefox/addon/enhancer-for-youtube/license/";
          free = false;
        };
        mozPermissions = [
          "storage"
          "*://www.youtube.com/*"
          "*://www.youtube.com/embed/*"
          "*://www.youtube.com/live_chat*"
          "*://www.youtube.com/shorts/*"
        ];
        platforms = platforms.all;
      };
    };
    "export-cookies-txt" = buildMozillaXpiAddon {
      pname = "export-cookies-txt";
      version = "0.3.2";
      addonId = "{36bdf805-c6f2-4f41-94d2-9b646342c1dc}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3403419/export_cookies_txt-0.3.2.xpi";
      sha256 = "8bb7d83fc0185c8e789ff1c81d8905cf0bba69294cebec861cca7b45abf1d2b7";
      meta = with lib;
      {
        homepage = "https://github.com/rotemdan/ExportCookies";
        description = "Export cookies to a Netscape format cookies.txt file.";
        license = licenses.mit;
        mozPermissions = [
          "storage"
          "cookies"
          "downloads"
          "tabs"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "export-tabs-urls-and-titles" = buildMozillaXpiAddon {
      pname = "export-tabs-urls-and-titles";
      version = "0.3.8";
      addonId = "{17165bd9-9b71-4323-99a5-3d4ce49f3d75}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4714917/export_tabs_urls_and_titles-0.3.8.xpi";
      sha256 = "d5abde3d9e5398a0aece7b5bb5e4993ff1abafb8223a7e8592ce544cfd738b46";
      meta = with lib;
      {
        homepage = "https://github.com/alct/export-tabs-urls";
        description = "List open tab URLs and titles, copy them to clipboard or save them to a file. Features: custom format (Markdown, HTML…), RegExp tab filter, group by window/tab group.";
        license = licenses.gpl3;
        mozPermissions = [ "storage" "tabs" "tabGroups" ];
        platforms = platforms.all;
      };
    };
    "exstatic" = buildMozillaXpiAddon {
      pname = "exstatic";
      version = "0.0.10";
      addonId = "{8a4101fc-747b-42b0-8f48-184df8cba172}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4244429/exstatic-0.0.10.xpi";
      sha256 = "7dbfa0a0ef15c63b5ebb2f10e92f1d2c5f5388d57274cc04339f1413e8b74dde";
      meta = with lib;
      {
        homepage = "https://github.com/KamWithK/exSTATic";
        description = "Zero effort language learning IMMERSION statistic collection and visualisation!\n\nYou read and get pretty stats and graphs to show your progress :)";
        license = licenses.gpl3;
        mozPermissions = [
          "storage"
          "unlimitedStorage"
          "tabs"
          "scripting"
          "downloads"
          "https://kamwithk.github.io/exSTATic/tracker.html"
          "file:///*/exSTATic/*/tracker.html"
          "file:///*/fjiikigkdpahddfcembbapebejanfnhf/*/tracker.html"
          "https://ttu-ebook.web.app/**"
          "https://reader.ttsu.app/**"
          "file:///**/ttu-ebook.web.app/**"
          "file:///**/reader.ttsu.app/**"
          "https://*/Manga/**.html"
          "file:///**/Manga/**.html"
          "https://kamwithk.github.io/exSTATic/stats.html"
          "file:///*/exSTATic/*/stats.html"
          "file:///*/fjiikigkdpahddfcembbapebejanfnhf/*/stats.html"
          "https://kamwithk.github.io/exSTATic/settings.html"
          "file:///*/exSTATic/*/settings.html"
          "file:///*/fjiikigkdpahddfcembbapebejanfnhf/*/settings.html"
        ];
        platforms = platforms.all;
      };
    };
    "external-application" = buildMozillaXpiAddon {
      pname = "external-application";
      version = "0.6.3";
      addonId = "{65b77238-bb05-470a-a445-ec0efe1d66c4}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5163556/external_application-0.6.3.xpi";
      sha256 = "30941b76862e9c9dbcbbdd7282f50175030745d7f40a07b4f245f8c86b81b7a4";
      meta = with lib;
      {
        homepage = "https://webextension.org/listing/external-application-button.html";
        description = "A highly customizable external application button and context-menu items";
        license = licenses.mpl20;
        mozPermissions = [
          "activeTab"
          "storage"
          "contextMenus"
          "nativeMessaging"
          "downloads"
          "notifications"
          "declarativeNetRequestWithHostAccess"
          "scripting"
        ];
        platforms = platforms.all;
      };
    };
    "facebook-container" = buildMozillaXpiAddon {
      pname = "facebook-container";
      version = "2.3.12";
      addonId = "@contain-facebook";
      url = "https://addons.mozilla.org/firefox/downloads/file/4451874/facebook_container-2.3.12.xpi";
      sha256 = "3369bd865877860e6d7d38399d5902b300d3d5737acb2d1342ff5beb1d3780c1";
      meta = with lib;
      {
        homepage = "https://github.com/mozilla/contain-facebook";
        description = "Prevent Facebook from tracking you around the web. The Facebook Container extension for Firefox helps you take control and isolate your web activity from Facebook.";
        license = licenses.mpl20;
        mozPermissions = [
          "<all_urls>"
          "browsingData"
          "contextualIdentities"
          "cookies"
          "management"
          "storage"
          "tabs"
          "webRequestBlocking"
          "webRequest"
        ];
        platforms = platforms.all;
      };
    };
    "facebook-tracking-removal" = buildMozillaXpiAddon {
      pname = "facebook-tracking-removal";
      version = "1.13.0";
      addonId = "{bb1b80be-e6b3-40a1-9b6e-9d4073343f0b}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4305679/facebook_tracking_removal-1.13.0.xpi";
      sha256 = "b0a963fa7f4850514166f26b46fa942efceefbb2876d15f176668548fb8100da";
      meta = with lib;
      {
        homepage = "https://github.com/mgziminsky/FacebookTrackingRemoval";
        description = "Removes Ads and the user interaction tracking on Facebook™.\nModified elements can optionally have a custom CSS style applied to them so that cleaned items can be more easily identified.";
        license = licenses.gpl3;
        mozPermissions = [
          "alarms"
          "declarativeNetRequestWithHostAccess"
          "scripting"
          "storage"
          "webNavigation"
          "*://*.facebook.com/*"
          "*://*.messenger.com/*"
          "*://*.facebookwkhpilnemxj7asaniu7vnjjbiltxjqhye3mhbshg7kx5tfyd.onion/*"
        ];
        platforms = platforms.all;
      };
    };
    "fake-filler" = buildMozillaXpiAddon {
      pname = "fake-filler";
      version = "4.1.0";
      addonId = "{7efbd09d-90ad-47fa-b91a-08c472bdf566}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4330661/fake_filler-4.1.0.xpi";
      sha256 = "e9580664551e42719df5bbc962e201dfa0d6db03bc414cb1c89a61b9597a0e3a";
      meta = with lib;
      {
        homepage = "https://fakefiller.com";
        description = "A form filler that fills all form inputs (textboxes, textareas, radio buttons, dropdowns, etc.) with fake and randomly generated data.\n\nThe purpose of this extension is to help developers and testers test forms quickly and easily.";
        license = {
          shortName = "allrightsreserved";
          fullName = "All Rights Reserved";
          url = "https://en.wikipedia.org/w/index.php?title=All_rights_reserved&oldid=1101263186";
          free = false;
        };
        mozPermissions = [
          "contextMenus"
          "activeTab"
          "storage"
          "scripting"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "fastforwardteam" = buildMozillaXpiAddon {
      pname = "fastforwardteam";
      version = "0.2383";
      addonId = "addon@fastforward.team";
      url = "https://addons.mozilla.org/firefox/downloads/file/4258067/fastforwardteam-0.2383.xpi";
      sha256 = "eec6328df3df1afe2cb6a331f6907669d804235551ea766d48655f8f831caf28";
      meta = with lib;
      {
        homepage = "https://fastforward.team";
        description = "Don't waste time with compliance. Use FastForward to skip annoying URL \"shorteners\".";
        license = licenses.unlicense;
        mozPermissions = [
          "alarms"
          "storage"
          "webNavigation"
          "tabs"
          "declarativeNetRequestWithHostAccess"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "fediact" = buildMozillaXpiAddon {
      pname = "fediact";
      version = "0.9.8.7";
      addonId = "{cca112bb-1ca6-4593-a2f1-38d808a19dda}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4049927/fediact-0.9.8.7.xpi";
      sha256 = "c0b0891d049a3ad9b8c7716c7f2b20d27d4082030bf806dd773561e51acfb387";
      meta = with lib;
      {
        homepage = "https://github.com/Lartsch/FediAct";
        description = "Simplifies interactions on other Mastodon instances than your own. Visit https://github.com/lartsch/FediAct for more.";
        license = licenses.mit;
        mozPermissions = [
          "storage"
          "alarms"
          "tabs"
          "https://*/*"
          "http://*/*"
          "*://*/*"
        ];
        platforms = platforms.all;
      };
    };
    "feedbroreader" = buildMozillaXpiAddon {
      pname = "feedbroreader";
      version = "4.16.3";
      addonId = "{a9c2ad37-e940-4892-8dce-cd73c6cbbc0c}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4254656/feedbroreader-4.16.3.xpi";
      sha256 = "1d588e721f68bdc965fb44d29376485502c622d5f26de33ca9312328530ade11";
      meta = with lib;
      {
        homepage = "http://nodetics.com/feedbro";
        description = "Advanced Feed Reader - Read news &amp; blogs or any RSS/Atom/RDF source.";
        license = {
          shortName = "allrightsreserved";
          fullName = "All Rights Reserved";
          url = "https://en.wikipedia.org/w/index.php?title=All_rights_reserved&oldid=1101263186";
          free = false;
        };
        mozPermissions = [
          "tabs"
          "http://*/"
          "https://*/"
          "storage"
          "unlimitedStorage"
          "notifications"
          "webRequest"
          "webRequestBlocking"
        ];
        platforms = platforms.all;
      };
    };
    "ff2mpv" = buildMozillaXpiAddon {
      pname = "ff2mpv";
      version = "6.0.0";
      addonId = "ff2mpv@yossarian.net";
      url = "https://addons.mozilla.org/firefox/downloads/file/4394631/ff2mpv-6.0.0.xpi";
      sha256 = "f5edb75698ebd73d7a6d4034a37636022019adde712379b7a43e741b2a179b9d";
      meta = with lib;
      {
        homepage = "https://github.com/woodruffw/ff2mpv";
        description = "Tries to play links in mpv.\n\nPress the toolbar button to play the current URL in mpv. Otherwise, right click on a URL and use the context  item to play an arbitrary URL.\n\nYou'll need the native client here: github.com/woodruffw/ff2mpv";
        license = licenses.mit;
        mozPermissions = [
          "nativeMessaging"
          "contextMenus"
          "activeTab"
          "storage"
          "scripting"
        ];
        platforms = platforms.all;
      };
    };
    "ficlab" = buildMozillaXpiAddon {
      pname = "ficlab";
      version = "1.1.2";
      addonId = "ficlab-helper@mozilla.org";
      url = "https://addons.mozilla.org/firefox/downloads/file/4994602/ficlab-1.1.2.xpi";
      sha256 = "9f87285bdfbdab3f8e9cbb8bb5e6f5b80913dd21f2077cce66993fd57f8a2b27";
      meta = with lib;
      {
        homepage = "https://www.ficlab.com/";
        description = "Download fanfiction as ebook files from a number of popular sites. Simple to use, with beautiful results.";
        license = {
          shortName = "ficlab";
          fullName = "Custom License for FicLab";
          url = "https://addons.mozilla.org/en-US/firefox/addon/ficlab/license/";
          free = false;
        };
        mozPermissions = [
          "downloads"
          "storage"
          "scripting"
          "alarms"
          "<all_urls>"
          "https://*.fanfiction.net/*"
          "https://*.fictionpress.com/*"
          "https://www.fimfiction.net/*"
          "https://literotica.com/*"
          "https://*.literotica.com/*"
          "https://archiveofourown.org/*"
          "https://www.archiveofourown.org/*"
          "https://starslibrary.net/*"
          "https://www.starslibrary.net/*"
          "https://www.asianfanfics.com/*"
          "https://www.inkitt.com/*"
          "https://getinkspired.com/*"
          "https://www.getinkspired.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "finicky" = buildMozillaXpiAddon {
      pname = "finicky";
      version = "0.2.0";
      addonId = "{294f2459-f2cf-4ab1-a822-342896cf0326}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4504197/finicky-0.2.0.xpi";
      sha256 = "22de0a386d92c9a69d45ad4338ef82d54c9cbc3cdfb416044f5e7ed5d3838e37";
      meta = with lib;
      {
        homepage = "https://github.com/johnste/finicky";
        description = "The Official Finicky Browser Extension. Requires Finicky (macOS only). Opens links in other applications by right clicking them or clicking them while pressing alt.";
        license = licenses.mit;
        mozPermissions = [ "contextMenus" "<all_urls>" ];
        platforms = platforms.all;
      };
    };
    "firefox-color" = buildMozillaXpiAddon {
      pname = "firefox-color";
      version = "2.1.7";
      addonId = "FirefoxColor@mozilla.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/3643624/firefox_color-2.1.7.xpi";
      sha256 = "b7fb07b6788f7233dd6223e780e189b4c7b956c25c40493c28d7020493249292";
      meta = with lib;
      {
        homepage = "https://color.firefox.com";
        description = "Build, save and share beautiful Firefox themes.";
        license = licenses.mpl20;
        mozPermissions = [
          "theme"
          "storage"
          "tabs"
          "https://color.firefox.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "firefox-translations" = buildMozillaXpiAddon {
      pname = "firefox-translations";
      version = "1.3.4buildid20230720.091143";
      addonId = "firefox-translations-addon@mozilla.org";
      url = "https://addons.mozilla.org/firefox/downloads/file/4141509/firefox_translations-1.3.4buildid20230720.091143.xpi";
      sha256 = "d2ad4d71079754aec1fab2a03294a5ab5992bd377c57561cfa331e61b5c440e3";
      meta = with lib;
      {
        homepage = "https://blog.mozilla.org/en/mozilla/local-translation-add-on-project-bergamot/";
        description = "Translate websites in your browser, privately, without using the cloud. The functionality from this extension is now integrated into Firefox.";
        license = licenses.mpl20;
        mozPermissions = [
          "<all_urls>"
          "tabs"
          "webNavigation"
          "storage"
          "mozillaAddons"
          "contextMenus"
        ];
        platforms = platforms.all;
      };
    };
    "firemonkey" = buildMozillaXpiAddon {
      pname = "firemonkey";
      version = "3.12";
      addonId = "firemonkey@eros.man";
      url = "https://addons.mozilla.org/firefox/downloads/file/5256256/firemonkey-3.12.xpi";
      sha256 = "aa81c1ad00c494c93610289e22c5d67c4689c5a5928c966bf039d7bb6f0319c9";
      meta = with lib;
      {
        homepage = "https://github.com/erosman/firemonkey";
        description = "Super Lightweight User Script and Style Manager";
        license = licenses.mpl20;
        mozPermissions = [
          "clipboardWrite"
          "cookies"
          "downloads"
          "idle"
          "menus"
          "notifications"
          "storage"
          "tabs"
          "unlimitedStorage"
          "webNavigation"
          "webRequest"
          "webRequestBlocking"
          "<all_urls>"
          "https://greasyfork.org/*/scripts/*"
          "https://sleazyfork.org/*/scripts/*"
          "*://*/*.user.js"
          "*://*/*.user.css"
          "file:///*.user.js"
          "file:///*.user.css"
        ];
        platforms = platforms.all;
      };
    };
    "firenvim" = buildMozillaXpiAddon {
      pname = "firenvim";
      version = "0.2.18";
      addonId = "firenvim@lacamb.re";
      url = "https://addons.mozilla.org/firefox/downloads/file/5510648/firenvim-0.2.18.xpi";
      sha256 = "5bb80666df384770c7ff34e35a69e8af5b16804c4f6743110b8a5e5cd03459bd";
      meta = with lib;
      {
        description = "Turn Firefox into a Neovim client.";
        license = licenses.gpl3;
        mozPermissions = [
          "alarms"
          "nativeMessaging"
          "scripting"
          "storage"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "flagfox" = buildMozillaXpiAddon {
      pname = "flagfox";
      version = "7.0.4";
      addonId = "{1018e4d6-728f-4b20-ad56-37578a4de76b}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5501190/flagfox-7.0.4.xpi";
      sha256 = "fc822ce950c7bc889caa887766799fa95b5874c49745b4ccc92b73ea51a22417";
      meta = with lib;
      {
        homepage = "https://flagfox.wordpress.com/";
        description = "Displays a country flag depicting the location of the current website's server and provides a multitude of tools such as site safety checks, whois, translation, validation, URL shortening, and more...";
        license = {
          shortName = "flagfox";
          fullName = "Flagfox License";
          url = "https://addons.mozilla.org/en-US/firefox/addon/flagfox/license/";
          free = false;
        };
        mozPermissions = [
          "storage"
          "clipboardRead"
          "clipboardWrite"
          "menus"
          "contextMenus"
          "notifications"
          "tabs"
          "webRequest"
          "dns"
          "cookies"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "flexheaders-alter-http-headers" = buildMozillaXpiAddon {
      pname = "flexheaders-alter-http-headers";
      version = "1.11.0";
      addonId = "flexheaders@harrisondeo.me.uk";
      url = "https://addons.mozilla.org/firefox/downloads/file/4974228/flexheaders_alter_http_headers-1.11.0.xpi";
      sha256 = "b5e97fafeaa78b46378ec9e812b99d9b8da36332435ecb4fd7b2503d81ca3d40";
      meta = with lib;
      {
        homepage = "https://github.com/harrisondeo/FlexHeader";
        description = "A lightweight yet powerful extension to modify HTTP headers on the fly. Unleash the power of FlexHeaders, the ultimate extension for developers and security-conscious users";
        license = licenses.mpl20;
        mozPermissions = [ "storage" "declarativeNetRequest" ];
        platforms = platforms.all;
      };
    };
    "floccus" = buildMozillaXpiAddon {
      pname = "floccus";
      version = "5.14.0";
      addonId = "floccus@handmadeideas.org";
      url = "https://addons.mozilla.org/firefox/downloads/file/5285330/floccus-5.14.0.xpi";
      sha256 = "05c9e7ffe9f915829ef7305e3af6ebcb30eeaf43777a5b312ad5257757a523b0";
      meta = with lib;
      {
        homepage = "https://floccus.org";
        description = "Securely synchronize bookmarks across Chrome, Firefox, Edge, and more using your own cloud storage.";
        license = licenses.mpl20;
        mozPermissions = [
          "*://*/*"
          "alarms"
          "bookmarks"
          "storage"
          "unlimitedStorage"
          "tabs"
          "tabGroups"
          "identity"
        ];
        platforms = platforms.all;
      };
    };
    "forget_me_not" = buildMozillaXpiAddon {
      pname = "forget_me_not";
      version = "2.2.8";
      addonId = "forget-me-not@lusito.info";
      url = "https://addons.mozilla.org/firefox/downloads/file/3577046/forget_me_not-2.2.8.xpi";
      sha256 = "0784456f4f992c143b7897ea7879ce6324d9cce295c29a848e7ed55d9c762be3";
      meta = with lib;
      {
        homepage = "https://github.com/Lusito/forget-me-not/";
        description = "Make the browser forget website data (like cookies, local storage, etc.), except for the data you want to keep by adding domains to a whitelist, graylist, blacklist, or redlist.";
        license = licenses.zlib;
        mozPermissions = [
          "storage"
          "tabs"
          "browsingData"
          "cookies"
          "downloads"
          "history"
          "notifications"
          "webNavigation"
          "webRequest"
          "webRequestBlocking"
          "contextualIdentities"
          "<all_urls>"
          "https://lusito.github.io/web-ext-translator/*"
        ];
        platforms = platforms.all;
      };
    };
    "form-history-control" = buildMozillaXpiAddon {
      pname = "form-history-control";
      version = "2.5.11.0";
      addonId = "formhistory@yahoo.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/4480664/form_history_control-2.5.11.0.xpi";
      sha256 = "50699d6d9d637f4a5048247b204c12dae85a444b82ba302c0d4d24e561920b91";
      meta = with lib;
      {
        homepage = "https://stephanmahieu.github.io/fhc-home/";
        description = "Manage form history entries (search, edit, cleanup, export/import) and easy text formfiller.\n\nAuto-save text entered in any form while typing to allow fast recovery when disaster strikes.";
        license = licenses.mit;
        mozPermissions = [
          "menus"
          "activeTab"
          "tabs"
          "storage"
          "alarms"
          "clipboardWrite"
          "*://*/*"
          "file:///*"
        ];
        platforms = platforms.all;
      };
    };
    "foxy-gestures" = buildMozillaXpiAddon {
      pname = "foxy-gestures";
      version = "1.2.12";
      addonId = "{e839c3f9-298e-4cd0-99e0-464431cb7c34}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3855097/foxy_gestures-1.2.12.xpi";
      sha256 = "f6bd22ab66c779425dbda853a91cd12014dc245f253b7fc822f5c8366f1203ea";
      meta = with lib;
      {
        homepage = "https://github.com/marklieberman/foxygestures";
        description = "Mouse gestures for Firefox. A web extension alternative to FireGestures created by a long time FireGestures user.";
        license = licenses.gpl3;
        mozPermissions = [
          "browserSettings"
          "cookies"
          "contextualIdentities"
          "sessions"
          "storage"
          "tabs"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "foxyproxy-standard" = buildMozillaXpiAddon {
      pname = "foxyproxy-standard";
      version = "9.10";
      addonId = "foxyproxy@eric.h.jung";
      url = "https://addons.mozilla.org/firefox/downloads/file/5384785/foxyproxy_standard-9.10.xpi";
      sha256 = "be3822abe7f201dfe7243b4265a2fea13205f5b6b9d56e9b1cb2b2d4e463cb5c";
      meta = with lib;
      {
        homepage = "https://getfoxyproxy.org/";
        description = "FoxyProxy is an open-source, advanced proxy management tool that completely replaces Firefox's limited proxying capabilities. No paid accounts are necessary; bring your own proxies or buy from any vendor. The original proxy tool, since 2006.";
        license = licenses.gpl2;
        mozPermissions = [
          "contextMenus"
          "downloads"
          "notifications"
          "proxy"
          "storage"
          "tabs"
          "webRequest"
          "webRequestAuthProvider"
        ];
        platforms = platforms.all;
      };
    };
    "foxytab" = buildMozillaXpiAddon {
      pname = "foxytab";
      version = "2.31";
      addonId = "foxytab@eros.man";
      url = "https://addons.mozilla.org/firefox/downloads/file/4066782/foxytab-2.31.xpi";
      sha256 = "5d8e5499bf4ccb6571d00a9ea885445fcb532c5dd090d5c57621d69098a4c77a";
      meta = with lib;
      {
        homepage = "https://github.com/erosman/support";
        description = "Collection of Tab Related Actions e.g. Duplicate, Close Duplicates, Close to the Left, Copy Title, Merge Windows, Save as PDF, Copy Urls Tab/All/Left/Right, Host keep/close/close other, Sort by URL/Title, Asce/Desc, Move, Reload, Reload Timer";
        license = licenses.mpl20;
        mozPermissions = [
          "bookmarks"
          "clipboardWrite"
          "contextualIdentities"
          "cookies"
          "downloads"
          "menus"
          "notifications"
          "storage"
          "tabs"
          "tabHide"
          "theme"
          "unlimitedStorage"
          "webRequest"
          "webRequestBlocking"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "fraidycat" = buildMozillaXpiAddon {
      pname = "fraidycat";
      version = "1.1.10";
      addonId = "{94060031-effe-4b93-89b4-9cd570217a8d}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3783967/fraidycat-1.1.10.xpi";
      sha256 = "2bf975fef065290e19d5e70722021fc65e8499bececbdd56c616462d5bf834f1";
      meta = with lib;
      {
        homepage = "https://fraidyc.at/";
        description = "Follow from afar. Follow blogs, wikis, Twitter, Instagram, Tumblr - anyone on nearly any blog-like network - from your browser. No notifications, no unread messages, no 'inbox'. Just a single page overview of all your follows.";
        license = licenses.mit;
        mozPermissions = [
          "http://*/"
          "https://*/"
          "https://m.facebook.com/*"
          "https://*.fbcdn.net/*"
          "https://www.instagram.com/*"
          "https://www.reddit.com/*"
          "https://pbs.twimg.com/*"
          "https://twitter.com/*"
          "storage"
          "tabs"
          "unlimitedStorage"
          "webRequest"
          "webRequestBlocking"
          "https://fraidyc.at/s/*"
          "*://*/*"
        ];
        platforms = platforms.all;
      };
    };
    "frame-extension" = buildMozillaXpiAddon {
      pname = "frame-extension";
      version = "0.12.1";
      addonId = "{77691beb-4c53-48de-ab20-6589a537717a}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4340672/frame_extension-0.12.1.xpi";
      sha256 = "8cf0529ccd4add0a412cc3b0b5fd22f1d5a0cbc871642254a31458ed93c2488b";
      meta = with lib;
      {
        homepage = "https://github.com/floating/frame";
        description = "This extension connects web apps to Frame. Frame is an Ethereum wallet that runs as a native desktop application. It manages all of your accounts, tokens and items and allows to seamlessly and securely connect them any app.";
        license = licenses.gpl3;
        mozPermissions = [
          "activeTab"
          "alarms"
          "idle"
          "scripting"
          "file://*/*"
          "http://*/*"
          "https://*/*"
          "http://twitter.com/*"
          "https://twitter.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "frankerfacez" = buildMozillaXpiAddon {
      pname = "frankerfacez";
      version = "4.80.4.0";
      addonId = "frankerfacez@frankerfacez.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/4687253/frankerfacez-4.80.4.0.xpi";
      sha256 = "e65fa18b9f5b30d105c5f649c3ba4a337deb0669dd45f99c8998e2878ca331eb";
      meta = with lib;
      {
        homepage = "https://www.frankerfacez.com";
        description = "The Twitch Enhancement Suite - Get custom emotes and tons of new features you'll never want to go without.";
        license = {
          shortName = "allrightsreserved";
          fullName = "All Rights Reserved";
          url = "https://en.wikipedia.org/w/index.php?title=All_rights_reserved&oldid=1101263186";
          free = false;
        };
        mozPermissions = [ "unlimitedStorage" "*://*.twitch.tv/*" ];
        platforms = platforms.all;
      };
    };
    "freedom-website-blocker" = buildMozillaXpiAddon {
      pname = "freedom-website-blocker";
      version = "19.2.0";
      addonId = "{37cf1a46-0300-4893-a483-248807035bbf}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5347177/freedom_website_blocker-19.2.0.xpi";
      sha256 = "f20428620194526bf7ac8d1771e4702615a421bef2f3866a1736813b93e24eba";
      meta = with lib;
      {
        homepage = "https://freedom.to/";
        description = "The Freedom website blocker gives you control over distracting websites, so you can focus on what matters most.";
        license = {
          shortName = "freedom.to";
          fullName = "freedom.to Terms of Service";
          url = "https://freedom.to/terms";
          free = false;
        };
        mozPermissions = [
          "declarativeNetRequestWithHostAccess"
          "storage"
          "notifications"
          "alarms"
        ];
        platforms = platforms.all;
      };
    };
    "french-dictionary" = buildMozillaXpiAddon {
      pname = "french-dictionary";
      version = "7.7";
      addonId = "fr-dicollecte@dictionaries.addons.mozilla.org";
      url = "https://addons.mozilla.org/firefox/downloads/file/4643589/dictionnaire_francais1-7.7.xpi";
      sha256 = "c445edc19091c7d30cd4314f43dac5a0b0a26feb43e02462af0b0e9d0b63028d";
      meta = with lib;
      {
        homepage = "https://grammalecte.net";
        description = "Spelling dictionary for the French language.";
        license = licenses.mpl20;
        mozPermissions = [];
        platforms = platforms.all;
      };
    };
    "french-language-pack" = buildMozillaXpiAddon {
      pname = "french-language-pack";
      version = "162.0.20261224.190828";
      addonId = "langpack-fr@firefox.mozilla.org";
      url = "https://addons.mozilla.org/firefox/downloads/file/5465058/francais_language_pack-162.0.20261224.190828.xpi";
      sha256 = "5e36b9bca5673e71a5e191674f813e129aa2aa2faf4696ca48d1791e9d798066";
      meta = with lib;
      {
        description = "Firefox Language Pack for Français (fr) – French";
        license = licenses.mpl20;
        mozPermissions = [];
        platforms = platforms.all;
      };
    };
    "furiganaize" = buildMozillaXpiAddon {
      pname = "furiganaize";
      version = "0.7.2";
      addonId = "{a2503cd4-4083-4c2f-bef2-37767a569867}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4032306/furiganaize-0.7.2.xpi";
      sha256 = "7545bc418f2afbc576b0e762f2b2fa0545d5d94f3f80737e5356d087a5951c0b";
      meta = with lib;
      {
        homepage = "https://github.com/kuanyui/Furiganaize";
        description = "Auto insert furigana (振り仮名) on Japanese kanji.";
        license = licenses.mit;
        mozPermissions = [
          "http://*/*"
          "https://*/*"
          "file://*/*"
          "<all_urls>"
          "activeTab"
          "tabs"
          "storage"
        ];
        platforms = platforms.all;
      };
    };
    "gaidhlig-language-pack" = buildMozillaXpiAddon {
      pname = "gaidhlig-language-pack";
      version = "162.0.20261224.190828";
      addonId = "langpack-gd@firefox.mozilla.org";
      url = "https://addons.mozilla.org/firefox/downloads/file/5465072/gaidhlig_language_pack-162.0.20261224.190828.xpi";
      sha256 = "1e42ac657a610fe923a8ff474167828d814c50afb8dd21656aa59e05cf25e218";
      meta = with lib;
      {
        description = "Firefox Language Pack for Gàidhlig (gd) – Scottish Gaelic";
        license = licenses.mpl20;
        mozPermissions = [];
        platforms = platforms.all;
      };
    };
    "gemini-in-sidebar" = buildMozillaXpiAddon {
      pname = "gemini-in-sidebar";
      version = "1.0.0";
      addonId = "{6668aea4-9581-44e0-8477-5f037252ccb5}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4279824/gemini_in_sidebar-1.0.0.xpi";
      sha256 = "a6e6bbf99fd9eb1dd3afd157652c029e6eb5e2952d956f445a5d3d903e724d67";
      meta = with lib;
      {
        homepage = "https://gemini.google.com/";
        description = "Displays Gemini in the sidebar, provides customizable keyboard shortcut and toggle button.";
        license = licenses.mit;
        mozPermissions = [];
        platforms = platforms.all;
      };
    };
    "geminize" = buildMozillaXpiAddon {
      pname = "geminize";
      version = "1.0.4";
      addonId = "{c72d8561-58ba-4250-b5b2-13cfea0b6c4e}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3708150/geminize-1.0.4.xpi";
      sha256 = "2a65389bde2db1333a8341b147a9919daf1356876771195d7c20f61e75ebc139";
      meta = with lib;
      {
        homepage = "https://gitlab.com/nocylah/geminize";
        description = "Explore Project Gemini sites from Firefox!";
        license = licenses.mit;
        mozPermissions = [ "activeTab" "storage" "webNavigation" ];
        platforms = platforms.all;
      };
    };
    "geo-spoof" = buildMozillaXpiAddon {
      pname = "geo-spoof";
      version = "2.3.0";
      addonId = "{a8f7e9c2-4d3b-4a1e-9f8c-7b6d5e4a3c2b}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5225343/geo_spoof-2.3.0.xpi";
      sha256 = "b3db408d506f35b489d3e02662461a7b6d4d78dacdd33d7f1bae2240ae990a6e";
      meta = with lib;
      {
        homepage = "https://www.geospoof.com";
        description = "Spoof geolocation, fake your GPS location and timezone — change your location to any city or sync it to your VPN. No account.";
        license = licenses.mit;
        mozPermissions = [
          "storage"
          "privacy"
          "proxy"
          "scripting"
          "alarms"
          "idle"
          "webRequest"
          "webRequestBlocking"
          "webRequestFilterResponse"
          "webRequestFilterResponse.serviceWorkerScript"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "geomys-source-links" = buildMozillaXpiAddon {
      pname = "geomys-source-links";
      version = "1.0.2";
      addonId = "pkg-geomys-dev@geomys.org";
      url = "https://addons.mozilla.org/firefox/downloads/file/4695503/geomys_source_links-1.0.2.xpi";
      sha256 = "7f046208941d3d0bad1cf2433644e18b937746ec4d868ecc24d6cb7b529dba86";
      meta = with lib;
      {
        homepage = "https://pkg.geomys.dev";
        description = "Redirect pkg.go.dev source links to pkg.geomys.dev, which displays the canonical source from the Go Modules Mirror.";
        license = licenses.bsd2;
        mozPermissions = [ "https://pkg.go.dev/*" ];
        platforms = platforms.all;
      };
    };
    "gesturefy" = buildMozillaXpiAddon {
      pname = "gesturefy";
      version = "3.2.19";
      addonId = "{506e023c-7f2b-40a3-8066-bc5deb40aebe}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5059402/gesturefy-3.2.19.xpi";
      sha256 = "03e7b5e0939123be873f79597e2ef0d7cb22acfae5d5ce4df83c1998011e8e5c";
      meta = with lib;
      {
        homepage = "https://github.com/Robbendebiene/Gesturefy";
        description = "Navigate, operate, and browse faster with mouse gestures! A customizable mouse gesture add-on with a variety of different commands.";
        license = licenses.gpl3;
        mozPermissions = [
          "<all_urls>"
          "storage"
          "notifications"
          "browserSettings"
        ];
        platforms = platforms.all;
      };
    };
    "ghostery" = buildMozillaXpiAddon {
      pname = "ghostery";
      version = "10.6.19";
      addonId = "firefox@ghostery.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5503391/ghostery-10.6.19.xpi";
      sha256 = "cbe470ca71a639e72c8b621464dd05af4a7a7b799cb2580fe998200af9ab2e3d";
      meta = with lib;
      {
        homepage = "http://www.ghostery.com/";
        description = "The best privacy tool and ad blocker extension for Firefox. Stop trackers, speed up websites and block ads everywhere including YouTube and Facebook.";
        license = licenses.gpl3;
        mozPermissions = [
          "alarms"
          "contextMenus"
          "cookies"
          "storage"
          "scripting"
          "tabs"
          "activeTab"
          "webNavigation"
          "webRequest"
          "webRequestBlocking"
          "unlimitedStorage"
          "http://*/*"
          "https://*/*"
          "ws://*/*"
          "wss://*/*"
          "*://www.youtube.com/*"
          "*://m.youtube.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "ghosttext" = buildMozillaXpiAddon {
      pname = "ghosttext";
      version = "26.5.12";
      addonId = "ghosttext@bfred.it";
      url = "https://addons.mozilla.org/firefox/downloads/file/4801976/ghosttext-26.5.12.xpi";
      sha256 = "82b920dae323578d5dc45d0715cf47e01de61b672f6dbcd1f0bd562da1e38ab1";
      meta = with lib;
      {
        homepage = "https://github.com/fregante/GhostText";
        description = "Use your text editor to write in your browser. Everything you type in the editor will be instantly updated in the browser (and vice versa).";
        license = licenses.mit;
        mozPermissions = [
          "activeTab"
          "contextMenus"
          "scripting"
          "storage"
          "http://localhost:4001/*"
        ];
        platforms = platforms.all;
      };
    };
    "gifs-for-github" = buildMozillaXpiAddon {
      pname = "gifs-for-github";
      version = "26.12.23";
      addonId = "{443bc2e2-8fa9-44ec-828a-fd84c0664f8d}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5459430/gifs_for_github-26.12.23.xpi";
      sha256 = "c666e98e40deda5296a1e12d2480f0a4fd9ce2ff6af46dbef48486e09f573c04";
      meta = with lib;
      {
        description = "Easily search GIPHY to add a GIF into any Github comment box.";
        license = {
          shortName = "allrightsreserved";
          fullName = "All Rights Reserved";
          url = "https://en.wikipedia.org/w/index.php?title=All_rights_reserved&oldid=1101263186";
          free = false;
        };
        mozPermissions = [
          "contextMenus"
          "activeTab"
          "storage"
          "scripting"
          "https://api.klipy.com/*"
          "https://api.giphy.com/*"
          "https://github.com/*"
          "https://gist.github.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "gitako-github-file-tree" = buildMozillaXpiAddon {
      pname = "gitako-github-file-tree";
      version = "3.15.4";
      addonId = "{983bd86b-9d6f-4394-92b8-63d844c4ce4c}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4668841/gitako_github_file_tree-3.15.4.xpi";
      sha256 = "851734bd764796dd0fdd4573b7e148a1e77f74e3eef5fd194ddd0dec5f4ef6d8";
      meta = with lib;
      {
        homepage = "https://github.com/EnixCoda/Gitako";
        description = "Gitako is a file tree extension for GitHub, available on Firefox, Chrome, and Edge.\n\nVideo intro: https://youtu.be/r4Ein-s2pN0\nHomepage: https://github.com/EnixCoda/Gitako";
        license = licenses.mit;
        mozPermissions = [
          "scripting"
          "storage"
          "contextMenus"
          "activeTab"
          "https://github.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "github-file-icons" = buildMozillaXpiAddon {
      pname = "github-file-icons";
      version = "1.5.2";
      addonId = "{85860b32-02a8-431a-b2b1-40fbd64c9c69}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4238111/github_file_icons-1.5.2.xpi";
      sha256 = "b7ad067981605e5396439bcc356a759c7cc7872a65ef6ad5eb4b6243239920b3";
      meta = with lib;
      {
        homepage = "https://github.com/xxhomey19/github-file-icon";
        description = "A Firefox Add-On which gives different filetypes different icons to GitHub, Gitlab, Bitbucket, gitea and gogs.";
        license = licenses.mit;
        mozPermissions = [
          "contextMenus"
          "storage"
          "activeTab"
          "https://github.com/*"
          "https://gitlab.com/*"
          "https://*.gogs.io/*"
          "https://*.gitea.io/*"
        ];
        platforms = platforms.all;
      };
    };
    "github-isometric-contributions" = buildMozillaXpiAddon {
      pname = "github-isometric-contributions";
      version = "2.0.2";
      addonId = "isometric-contributions@jasonlong.me";
      url = "https://addons.mozilla.org/firefox/downloads/file/5451926/github_isometric_contributions-2.0.2.xpi";
      sha256 = "08decb57150ba48c0763ca87192835a8c494e8c68f4a9cee2cbe394c3279c96d";
      meta = with lib;
      {
        description = "Renders an isometric pixel view of GitHub contribution graphs.";
        license = licenses.mit;
        mozPermissions = [ "https://github.com/" "https://github.com/*" ];
        platforms = platforms.all;
      };
    };
    "github-issue-link-status" = buildMozillaXpiAddon {
      pname = "github-issue-link-status";
      version = "25.3.18";
      addonId = "issue-link-status@bfred.it";
      url = "https://addons.mozilla.org/firefox/downloads/file/4456710/github_issue_link_status-25.3.18.xpi";
      sha256 = "a42c55ef8b7a0f548a9d0c9a1c998289ff2f5f6220a07bc3e5378d9988df3345";
      meta = with lib;
      {
        homepage = "https://github.com/fregante/github-issue-link-status";
        description = "Colorize issue and PR links to see their status (open, closed, merged)";
        license = licenses.mit;
        mozPermissions = [
          "storage"
          "contextMenus"
          "activeTab"
          "https://github.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "gloc" = buildMozillaXpiAddon {
      pname = "gloc";
      version = "10.0.15";
      addonId = "{bc2166c4-e7a2-46d5-ad9e-342cef57f1f7}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4508999/gloc-10.0.15.xpi";
      sha256 = "3671b1cb99d37f50e644c87c7cae6262b7c64d251123fd382558bf0cdc771149";
      meta = with lib;
      {
        homepage = "https://github.com/kas-elvirov/gloc";
        description = "Github Gloc - counts locs on GitHub pages";
        license = licenses.gpl2;
        mozPermissions = [ "storage" "*://github.com/*" ];
        platforms = platforms.all;
      };
    };
    "gnome-shell-integration" = buildMozillaXpiAddon {
      pname = "gnome-shell-integration";
      version = "12.1";
      addonId = "chrome-gnome-shell@gnome.org";
      url = "https://addons.mozilla.org/firefox/downloads/file/4591252/gnome_shell_integration-12.1.xpi";
      sha256 = "815bfc08a2a78ca7a7a7d59c5404a2066bbac6173113c19f1eae3a6b7a839db5";
      meta = with lib;
      {
        homepage = "https://gnome.pages.gitlab.gnome.org/gnome-browser-integration/pages/gnome-browser-integration.html";
        description = "This extension provides integration with GNOME Shell and the corresponding extensions repository https://extensions.gnome.org";
        license = licenses.gpl3;
        mozPermissions = [
          "nativeMessaging"
          "notifications"
          "storage"
          "tabs"
          "https://extensions.gnome.org/*"
          "https://extensions-next.gnome.org/*"
        ];
        platforms = platforms.all;
      };
    };
    "gnu_terry_pratchett" = buildMozillaXpiAddon {
      pname = "gnu_terry_pratchett";
      version = "0.5resigned1";
      addonId = "jid1-HGPgB0x6133Hig@jetpack";
      url = "https://addons.mozilla.org/firefox/downloads/file/4270754/gnu_terry_pratchett-0.5resigned1.xpi";
      sha256 = "0a3a5cfd4d958bfb69e784b50b5bf03a82ebb0f5649e28d5140c50791cc349e8";
      meta = with lib;
      {
        description = "Display the X-Clacks-Overhead in Clacks Semaphore";
        license = licenses.gpl2;
        mozPermissions = [ "webRequest" "tabs" "alarms" "<all_urls>" ];
        platforms = platforms.all;
      };
    };
    "google-cal-event-merge" = buildMozillaXpiAddon {
      pname = "google-cal-event-merge";
      version = "2.2.1";
      addonId = "{8b4a69b6-0502-45e6-ba61-92c041c46ac3}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3286178/google_cal_event_merge-2.2.1.xpi";
      sha256 = "ab8096ae6e5e822dcabacf74bf9e566e49cc9baf94b37b33e574dfec8086ecd8";
      meta = with lib;
      {
        description = "Chrome extension that visually merges the same event on multiple Google Calendars into one event.\n\nSource: https://github.com/imightbeamy/gcal-multical-event-merge";
        license = licenses.gpl3;
        mozPermissions = [
          "https://www.google.com/calendar/*"
          "https://calendar.google.com/*"
          "storage"
          "https://calendar.google.com/calendar/*"
        ];
        platforms = platforms.all;
      };
    };
    "google-container" = buildMozillaXpiAddon {
      pname = "google-container";
      version = "1.5.4";
      addonId = "@contain-google";
      url = "https://addons.mozilla.org/firefox/downloads/file/3736912/google_container-1.5.4.xpi";
      sha256 = "47a7c0e85468332a0d949928d8b74376192cde4abaa14280002b3aca4ec814d0";
      meta = with lib;
      {
        homepage = "https://github.com/containers-everywhere/contain-google";
        description = "THIS IS NOT AN OFFICIAL ADDON FROM MOZILLA!\nIt is a fork of the Facebook Container addon.\n\nPrevent Google from tracking you around the web. The Google Container extension helps you take control and isolate your web activity from Google.";
        license = licenses.mpl20;
        mozPermissions = [
          "<all_urls>"
          "contextualIdentities"
          "cookies"
          "management"
          "tabs"
          "webRequestBlocking"
          "webRequest"
          "storage"
        ];
        platforms = platforms.all;
      };
    };
    "gopass-bridge" = buildMozillaXpiAddon {
      pname = "gopass-bridge";
      version = "2.1.2";
      addonId = "{eec37db0-22ad-4bf1-9068-5ae08df8c7e9}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5511553/gopass_bridge-2.1.2.xpi";
      sha256 = "d74a91bcc9e7c36e632c05a529b93bf9d7ee66e4ffc121002957e1523468519c";
      meta = with lib;
      {
        homepage = "https://github.com/gopasspw/gopassbridge";
        description = "Gopass Bridge allows searching, inserting and managing login credentials from the gopass password manager.";
        license = licenses.mit;
        mozPermissions = [
          "<all_urls>"
          "activeTab"
          "clipboardWrite"
          "storage"
          "nativeMessaging"
          "notifications"
          "webRequest"
          "webRequestBlocking"
          "http://*/*"
          "https://*/*"
        ];
        platforms = platforms.all;
      };
    };
    "grammalecte-fr" = buildMozillaXpiAddon {
      pname = "grammalecte-fr";
      version = "2.3.0";
      addonId = "French-GC@grammalecte.net";
      url = "https://addons.mozilla.org/firefox/downloads/file/4643560/grammalecte_fr-2.3.0.xpi";
      sha256 = "443030004dbf62ecd5fc42f7b96872b96c9e3765f1cba4704a2a4170bb945256";
      meta = with lib;
      {
        homepage = "https://grammalecte.net";
        description = "French grammar checker.\nIncluded: conjugation tool, lexicographer, text formatter and spelling dictionaries.";
        license = licenses.gpl3;
        mozPermissions = [
          "*://localhost/*"
          "*://dic.grammalecte.net/*"
          "activeTab"
          "contextMenus"
          "cookies"
          "downloads"
          "clipboardWrite"
          "storage"
          "<all_urls>"
          "*://*.wikisource.org/*"
          "*://*.wikipedia.org/*"
          "*://*.wiktionary.org/*"
        ];
        platforms = platforms.all;
      };
    };
    "grammarly" = buildMozillaXpiAddon {
      pname = "grammarly";
      version = "8.941.0";
      addonId = "87677a2c52b84ad3a151a4a72f5bd3c4@jetpack";
      url = "https://addons.mozilla.org/firefox/downloads/file/5387167/grammarly_1-8.941.0.xpi";
      sha256 = "ca2fae7a2f428147de2a18e2d1ab46eb302712f984384c8711313b34ffe009ca";
      meta = with lib;
      {
        homepage = "http://grammarly.com";
        description = "From blank page to polished draft, Grammarly’s AI helps you write faster and stronger. Get real-time grammar fixes, tone transformations, and instant content generation right where you write in Firefox.";
        license = {
          shortName = "grammarly";
          fullName = "Grammarly Terms of Service and License Agreement";
          url = "https://www.grammarly.com/terms";
          free = false;
        };
        mozPermissions = [
          "http://*/*"
          "https://*/*"
          "tabs"
          "notifications"
          "cookies"
          "identity"
          "storage"
          "<all_urls>"
          "*://docs.google.com/*"
          "*://*.atlassian.net/*"
          "*://mail.google.com/*"
          "*://*.mail.google.com/*"
          "*://quora.com/*"
          "*://*.quora.com/*"
          "*://*.slack.com/*"
          "*://*.blackboard.com/*"
          "*://*.blogger.com/*"
          "*://publish.buffer.com/*"
          "*://*.publish.buffer.com/*"
          "*://facebook.com/*"
          "*://*.facebook.com/*"
          "*://calendar.google.com/*"
          "*://*.calendar.google.com/*"
          "*://keep.google.com/*"
          "*://*.keep.google.com/*"
          "*://intercom.io/*"
          "*://*.intercom.io/*"
          "*://linkedin.com/*"
          "*://*.linkedin.com/*"
          "*://medium.com/*"
          "*://*.medium.com/*"
          "*://messenger.com/*"
          "*://*.messenger.com/*"
          "*://teams.microsoft.com/*"
          "*://*.teams.microsoft.com/*"
          "*://translate.google.com/*"
          "*://*.translate.google.com/*"
          "*://reddit.com/*"
          "*://*.reddit.com/*"
          "*://youtube.com/*"
          "*://*.youtube.com/*"
          "*://twitter.com/*"
          "*://*.twitter.com/*"
          "*://x.com/*"
          "*://*.x.com/*"
          "*://*.lightning.force.com/*"
          "*://trello.com/*"
          "*://*.trello.com/*"
          "*://upwork.com/*"
          "*://*.upwork.com/*"
          "*://web.whatsapp.com/*"
          "*://*.web.whatsapp.com/*"
          "*://wix.com/*"
          "*://*.wix.com/*"
          "*://wordpress.com/*"
          "*://*.wordpress.com/*"
          "*://*.zendesk.com/*"
          "*://wattpad.com/*"
          "*://*.wattpad.com/*"
          "*://onlinechatdashboard.com/*"
          "*://*.onlinechatdashboard.com/*"
          "*://wordcounter.net/*"
          "*://*.wordcounter.net/*"
          "*://fiverr.com/*"
          "*://*.fiverr.com/*"
          "*://educationperfect.com/*"
          "*://*.educationperfect.com/*"
          "*://apclassroom.collegeboard.org/*"
          "*://*.apclassroom.collegeboard.org/*"
          "*://studio.youtube.com/*"
          "*://*.studio.youtube.com/*"
          "*://chat.google.com/*"
          "*://*.chat.google.com/*"
          "*://twitch.tv/*"
          "*://*.twitch.tv/*"
          "*://papago.naver.com/*"
          "*://*.papago.naver.com/*"
          "*://readworks.org/*"
          "*://*.readworks.org/*"
          "*://app.nearpod.com/*"
          "*://*.app.nearpod.com/*"
          "*://mail.aol.com/*"
          "*://*.mail.aol.com/*"
          "*://github.com/*"
          "*://*.github.com/*"
          "*://coursera.org/*"
          "*://*.coursera.org/*"
          "*://commonlit.org/*"
          "*://*.commonlit.org/*"
          "*://classroom.google.com/*"
          "*://*.classroom.google.com/*"
          "*://app.seesaw.me/*"
          "*://*.app.seesaw.me/*"
          "*://forms.office.com/*"
          "*://*.forms.office.com/*"
          "*://outlook.live.com/*"
          "*://*.outlook.live.com/*"
          "*://outlook.office.com/*"
          "*://*.outlook.office.com/*"
          "*://outlook.cloud.microsoft/*"
          "*://*.outlook.cloud.microsoft/*"
          "*://docs.google.com/document/*"
          "https://*.overleaf.com/*"
          "*://officeapps.live.com/*"
          "*://*.officeapps.live.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "granted" = buildMozillaXpiAddon {
      pname = "granted";
      version = "1.1.2";
      addonId = "{b5e0e8de-ebfe-4306-9528-bcc18241a490}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4086622/granted-1.1.2.xpi";
      sha256 = "f24bcab717460ec99cc0e70efa079fa8a6cf5f5af6c3e6b9532578714fb8f7bc";
      meta = with lib;
      {
        description = "View multiple cloud accounts and regions in a single browser.";
        license = licenses.mit;
        mozPermissions = [ "contextualIdentities" "cookies" "tabs" "storage" ];
        platforms = platforms.all;
      };
    };
    "grasp" = buildMozillaXpiAddon {
      pname = "grasp";
      version = "1.0.2.2";
      addonId = "{37e42980-a7c9-473c-96d5-13f18e0efc74}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4670997/grasp-1.0.2.2.xpi";
      sha256 = "9707881161c493b9ebbf720b11c627363303d873f21b57877dbe83df41e75d41";
      meta = with lib;
      {
        homepage = "https://github.com/karlicoss/grasp";
        description = "A reliable way of capturing and tagging web pages and content";
        license = licenses.mit;
        mozPermissions = [ "storage" "notifications" "activeTab" "scripting" ];
        platforms = platforms.all;
      };
    };
    "greasemonkey" = buildMozillaXpiAddon {
      pname = "greasemonkey";
      version = "4.14";
      addonId = "{e4a8a97b-f2ed-450b-b12d-ee082ba24781}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4833089/greasemonkey-4.14.xpi";
      sha256 = "87aa409675ad622588f17102b75c19405b9d628183e827881d72060d25e4ed5a";
      meta = with lib;
      {
        homepage = "http://www.greasespot.net/";
        description = "Customize the way a web page displays or behaves, by using small bits of JavaScript.";
        license = licenses.mit;
        mozPermissions = [
          "<all_urls>"
          "clipboardWrite"
          "cookies"
          "downloads"
          "notifications"
          "storage"
          "tabs"
          "unlimitedStorage"
          "webNavigation"
          "webRequest"
          "webRequestBlocking"
        ];
        platforms = platforms.all;
      };
    };
    "gruvbox-dark-theme" = buildMozillaXpiAddon {
      pname = "gruvbox-dark-theme";
      version = "1.1";
      addonId = "{eb8c4a94-e603-49ef-8e81-73d3c4cc04ff}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3595905/gruvbox_dark_theme-1.1.xpi";
      sha256 = "de417b35a4747f5c51b2b73dd8db9d484953fcd8909f0c7d936ca7fc6f8ca4e2";
      meta = with lib;
      {
        homepage = "https://codeberg.org/calvinchd/GruvboxDarkFirefoxTheme";
        description = "Gruvbox dark theme for Firefox. Using https://github.com/morhetz/gruvbox color palette";
        license = licenses.cc-by-30;
        mozPermissions = [];
        platforms = platforms.all;
      };
    };
    "gsconnect" = buildMozillaXpiAddon {
      pname = "gsconnect";
      version = "8";
      addonId = "gsconnect@andyholmes.github.io";
      url = "https://addons.mozilla.org/firefox/downloads/file/3626312/gsconnect-8.xpi";
      sha256 = "68b2fe0a9e064ccf869af5a9021f4d90661b8b05ca330c39d852a6cc1aa92274";
      meta = with lib;
      {
        homepage = "https://github.com/andyholmes/gnome-shell-extension-gsconnect";
        description = "Share links with GSConnect, direct to the browser or by SMS. Requires at least v7 of the Gnome Shell extension to function.";
        license = licenses.gpl2;
        mozPermissions = [ "nativeMessaging" "tabs" "contextMenus" ];
        platforms = platforms.all;
      };
    };
    "gumbo-twitch-companion" = buildMozillaXpiAddon {
      pname = "gumbo-twitch-companion";
      version = "1.22.1";
      addonId = "{59a39734-1e66-452e-a7b8-cc79f72062f0}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5388739/gumbo_twitch_companion-1.22.1.xpi";
      sha256 = "2e772dc8a01bf309da874454d66f9f21718a26bcedbfaa64abb7e4dc14eb858e";
      meta = with lib;
      {
        homepage = "https://github.com/seldszar/gumbo";
        description = "Swollen companion keeping you updated on your Twitch experience";
        license = licenses.mit;
        mozPermissions = [ "alarms" "notifications" "storage" ];
        platforms = platforms.all;
      };
    };
    "h264ify" = buildMozillaXpiAddon {
      pname = "h264ify";
      version = "1.1.0";
      addonId = "jid1-TSgSxBhncsPBWQ@jetpack";
      url = "https://addons.mozilla.org/firefox/downloads/file/3398929/h264ify-1.1.0.xpi";
      sha256 = "87bd3c4ab1a2359c01a1d854d7db8428b44316fef5b2ac09e228c5318c57a515";
      meta = with lib;
      {
        description = "Makes YouTube stream H.264 videos instead of VP8/VP9 videos";
        license = licenses.mit;
        mozPermissions = [
          "storage"
          "*://*.youtube.com/*"
          "*://*.youtube-nocookie.com/*"
          "*://*.youtu.be/*"
        ];
        platforms = platforms.all;
      };
    };
    "hackontext" = buildMozillaXpiAddon {
      pname = "hackontext";
      version = "1.4";
      addonId = "hackontext@d3vil0p3r";
      url = "https://addons.mozilla.org/firefox/downloads/file/4488137/hackontext-1.4.xpi";
      sha256 = "c80926181e09adf7243289290c372b5aef5b4fb224bd8b7e812940137d6b5a88";
      meta = with lib;
      {
        homepage = "https://github.com/D3vil0per/hackontext";
        description = "Copy parameters to your favourite infosec tool.";
        license = licenses.gpl3;
        mozPermissions = [
          "contextMenus"
          "activeTab"
          "cookies"
          "webRequest"
          "tabs"
          "clipboardWrite"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "hacktools" = buildMozillaXpiAddon {
      pname = "hacktools";
      version = "0.4.0";
      addonId = "{f1423c11-a4e2-4709-a0f8-6d6a68c83d08}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3901885/hacktools-0.4.0.xpi";
      sha256 = "96cfad19c851e4c3788ebe34eca7a268414c3cf642137133f30a6c3fcbccefe3";
      meta = with lib;
      {
        homepage = "https://github.com/LasCC/Hack-Tools";
        description = "Hacktools, is a web extension facilitating your web application penetration tests, it includes cheat sheets as well as all the tools used during a test such as XSS payloads, Reverse shells to test your web application.";
        license = licenses.lgpl3;
        mozPermissions = [ "devtools" ];
        platforms = platforms.all;
      };
    };
    "hcfy" = buildMozillaXpiAddon {
      pname = "hcfy";
      version = "10.14.1";
      addonId = "{0982b844-4f35-48b7-9811-6832d916f21c}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4334571/hcfy-10.14.1.xpi";
      sha256 = "3ac441b21c1d5423ea96a7cafd1cbc74bc895990e5d7dfd58167cb43c88fb255";
      meta = with lib;
      {
        homepage = "https://hcfy.ai";
        description = "一站式划词 / 截图 / 网页全文 / 音视频 AI 翻译扩展，支持谷歌、DeepL、ChatGPT、百度等 9 个国内外主流翻译服务，均可用于全文翻译。能在 PDF 里使用。支持辅助键、快捷键、悬浮取词。";
        license = {
          shortName = "allrightsreserved";
          fullName = "All Rights Reserved";
          url = "https://en.wikipedia.org/w/index.php?title=All_rights_reserved&oldid=1101263186";
          free = false;
        };
        mozPermissions = [
          "<all_urls>"
          "contextMenus"
          "storage"
          "clipboardWrite"
          "clipboardRead"
          "webRequest"
          "webRequestBlocking"
          "alarms"
        ];
        platforms = platforms.all;
      };
    };
    "header-editor" = buildMozillaXpiAddon {
      pname = "header-editor";
      version = "5.7.0";
      addonId = "headereditor-amo@addon.firefoxcn.net";
      url = "https://addons.mozilla.org/firefox/downloads/file/5441461/header_editor-5.7.0.xpi";
      sha256 = "f480e08c8d387b697576351a61ebca1925c5753a71d688d5edfa7fc270ef3714";
      meta = with lib;
      {
        homepage = "https://he.firefoxcn.net/en/";
        description = "Manage browser's requests, include modify the request headers and response headers, redirect requests, cancel requests";
        license = licenses.gpl2;
        mozPermissions = [
          "tabs"
          "storage"
          "unlimitedStorage"
          "webRequest"
          "webRequestBlocking"
          "declarativeNetRequest"
          "*://*/*"
          "ws://*/*"
          "wss://*/*"
          "file:///*"
          "https://login.microsoftonline.com/common/oauth2/nativeclient*"
          "https://ext.firefoxcn.net/login/callback/*"
          "https://oauth.yandex.ru/verification_code*"
        ];
        platforms = platforms.all;
      };
    };
    "history-cleaner" = buildMozillaXpiAddon {
      pname = "history-cleaner";
      version = "1.7.0";
      addonId = "{a138007c-5ff6-4d10-83d9-0afaf0efbe5e}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4403189/history_cleaner-1.7.0.xpi";
      sha256 = "9ea2580067ebb99273e5a5b1a68e3e647b8e057d7246a58c6512599c07fcf14d";
      meta = with lib;
      {
        homepage = "https://github.com/Rayquaza01/HistoryCleaner";
        description = "Deletes browsing history older than a specified number of days.";
        license = licenses.mit;
        mozPermissions = [ "history" "storage" "idle" "alarms" ];
        platforms = platforms.all;
      };
    };
    "historyblock" = buildMozillaXpiAddon {
      pname = "historyblock";
      version = "2.2";
      addonId = "historyblock@kain";
      url = "https://addons.mozilla.org/firefox/downloads/file/4579697/historyblock-2.2.xpi";
      sha256 = "66bb3778b63adc8e4695b69cb54c063dc8ae3ea7f24ed17c0b44955b1135a407";
      meta = with lib;
      {
        homepage = "https://github.com/kainsavage/HistoryBlock";
        description = "Cover your tracks!";
        license = licenses.mpl20;
        mozPermissions = [
          "sessions"
          "tabs"
          "history"
          "storage"
          "contextMenus"
        ];
        platforms = platforms.all;
      };
    };
    "hls-stream-detector" = buildMozillaXpiAddon {
      pname = "hls-stream-detector";
      version = "2.11.7";
      addonId = "@m3u8link";
      url = "https://addons.mozilla.org/firefox/downloads/file/4136128/hls_stream_detector-2.11.7.xpi";
      sha256 = "6d7163dc6cd0eb82d951c551cffc2c796023117b071c20eee8e20c4e11155c49";
      meta = with lib;
      {
        description = "This addon provides an easy way to keep track of manifests and subtitles used by various streaming protocols. Also allows for detecting custom file types and downloading media files.";
        license = licenses.mpl20;
        mozPermissions = [
          "<all_urls>"
          "clipboardWrite"
          "downloads"
          "notifications"
          "storage"
          "tabs"
          "webRequest"
        ];
        platforms = platforms.all;
      };
    };
    "holodex-plus" = buildMozillaXpiAddon {
      pname = "holodex-plus";
      version = "1.1.0";
      addonId = "{7ff078b3-b3e9-44df-a646-45c702b2e17c}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5484281/holodex_plus-1.1.0.xpi";
      sha256 = "d6e665561f20383cacf3e533ef8b476e2ede603c8d34ef549a8f7dd3dfaa958b";
      meta = with lib;
      {
        homepage = "https://holodex.net";
        description = "Holodex.net companion extension for enhancing the viewing experience";
        license = licenses.mit;
        mozPermissions = [
          "tabs"
          "storage"
          "contextMenus"
          "webRequest"
          "declarativeNetRequestWithHostAccess"
          "*://*.holodex.net/*"
          "*://*.youtube.com/live_chat*"
          "*://*.youtube.com/*"
          "*://*.youtube.com/embed/*"
        ];
        platforms = platforms.all;
      };
    };
    "hoppscotch" = buildMozillaXpiAddon {
      pname = "hoppscotch";
      version = "0.37";
      addonId = "postwoman-firefox@postwoman.io";
      url = "https://addons.mozilla.org/firefox/downloads/file/4395029/hoppscotch-0.37.xpi";
      sha256 = "41895cd06f65d47e3c61e71d5e9ba1312590f7c51aaa165fe63ec925fd6cc030";
      meta = with lib;
      {
        homepage = "https://github.com/hoppscotch/hoppscotch-extension";
        description = "Removes CORS restrictions for cross-origin requests, particularly those to localhost. It essentially allows Hoppscotch to make requests that might otherwise be blocked by the browser's security policies.";
        license = licenses.mit;
        mozPermissions = [ "storage" "tabs" "cookies" "scripting" ];
        platforms = platforms.all;
      };
    };
    "hover-zoom-plus" = buildMozillaXpiAddon {
      pname = "hover-zoom-plus";
      version = "1.2.0";
      addonId = "{92e6fe1c-6e1d-44e1-8bc6-d309e59406af}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5494953/hover_zoom_plus-1.2.0.xpi";
      sha256 = "6dda425e3aa13c775284b11339168c7f26e0e1a6ca5430a9915ee02895172223";
      meta = with lib;
      {
        homepage = "https://github.com/extesy/hoverzoom/";
        description = "Zoom images/videos on all your favorite websites (Facebook, Amazon, etc). Simply hover your mouse over the image to enlarge it.";
        license = licenses.mit;
        mozPermissions = [
          "declarativeNetRequest"
          "scripting"
          "storage"
          "tabs"
          "unlimitedStorage"
          "<all_urls>"
          "*://*.duckduckgo.com/*"
          "*://*.google.ad/*"
          "*://*.google.ae/*"
          "*://*.google.am/*"
          "*://*.google.as/*"
          "*://*.google.at/*"
          "*://*.google.az/*"
          "*://*.google.ba/*"
          "*://*.google.be/*"
          "*://*.google.bg/*"
          "*://*.google.bi/*"
          "*://*.google.bj/*"
          "*://*.google.bs/*"
          "*://*.google.ca/*"
          "*://*.google.cat/*"
          "*://*.google.cd/*"
          "*://*.google.cf/*"
          "*://*.google.cg/*"
          "*://*.google.ch/*"
          "*://*.google.ci/*"
          "*://*.google.cl/*"
          "*://*.google.cn/*"
          "*://*.google.co.bw/*"
          "*://*.google.co.ck/*"
          "*://*.google.co.cr/*"
          "*://*.google.co.id/*"
          "*://*.google.co.il/*"
          "*://*.google.co.in/*"
          "*://*.google.co.jp/*"
          "*://*.google.co.ke/*"
          "*://*.google.co.kr/*"
          "*://*.google.co.ls/*"
          "*://*.google.co.ma/*"
          "*://*.google.co.mz/*"
          "*://*.google.co.nz/*"
          "*://*.google.co.th/*"
          "*://*.google.co.tz/*"
          "*://*.google.co.ug/*"
          "*://*.google.co.uk/*"
          "*://*.google.co.uz/*"
          "*://*.google.co.ve/*"
          "*://*.google.co.vi/*"
          "*://*.google.co.za/*"
          "*://*.google.co.zm/*"
          "*://*.google.co.zw/*"
          "*://*.google.com.af/*"
          "*://*.google.com.ag/*"
          "*://*.google.com.ai/*"
          "*://*.google.com.ar/*"
          "*://*.google.com.au/*"
          "*://*.google.com.bd/*"
          "*://*.google.com.bh/*"
          "*://*.google.com.bn/*"
          "*://*.google.com.bo/*"
          "*://*.google.com.br/*"
          "*://*.google.com.by/*"
          "*://*.google.com.bz/*"
          "*://*.google.com.co/*"
          "*://*.google.com.cu/*"
          "*://*.google.com.cy/*"
          "*://*.google.com.do/*"
          "*://*.google.com.ec/*"
          "*://*.google.com.eg/*"
          "*://*.google.com.et/*"
          "*://*.google.com.fj/*"
          "*://*.google.com.gh/*"
          "*://*.google.com.gi/*"
          "*://*.google.com.gt/*"
          "*://*.google.com.hk/*"
          "*://*.google.com.jm/*"
          "*://*.google.com.kh/*"
          "*://*.google.com.kw/*"
          "*://*.google.com.lb/*"
          "*://*.google.com.ly/*"
          "*://*.google.com.mt/*"
          "*://*.google.com.mx/*"
          "*://*.google.com.my/*"
          "*://*.google.com.na/*"
          "*://*.google.com.nf/*"
          "*://*.google.com.ng/*"
          "*://*.google.com.ni/*"
          "*://*.google.com.np/*"
          "*://*.google.com.om/*"
          "*://*.google.com.pa/*"
          "*://*.google.com.pe/*"
          "*://*.google.com.ph/*"
          "*://*.google.com.pk/*"
          "*://*.google.com.pr/*"
          "*://*.google.com.py/*"
          "*://*.google.com.qa/*"
          "*://*.google.com.sa/*"
          "*://*.google.com.sb/*"
          "*://*.google.com.sg/*"
          "*://*.google.com.sl/*"
          "*://*.google.com.sv/*"
          "*://*.google.com.tj/*"
          "*://*.google.com.tr/*"
          "*://*.google.com.tw/*"
          "*://*.google.com.ua/*"
          "*://*.google.com.uy/*"
          "*://*.google.com.vc/*"
          "*://*.google.com.vn/*"
          "*://*.google.com/*"
          "*://*.google.cz/*"
          "*://*.google.de/*"
          "*://*.google.dj/*"
          "*://*.google.dk/*"
          "*://*.google.dm/*"
          "*://*.google.dz/*"
          "*://*.google.ee/*"
          "*://*.google.es/*"
          "*://*.google.fi/*"
          "*://*.google.fm/*"
          "*://*.google.fr/*"
          "*://*.google.ga/*"
          "*://*.google.ge/*"
          "*://*.google.gg/*"
          "*://*.google.gl/*"
          "*://*.google.gm/*"
          "*://*.google.gp/*"
          "*://*.google.gr/*"
          "*://*.google.gy/*"
          "*://*.google.hn/*"
          "*://*.google.hr/*"
          "*://*.google.ht/*"
          "*://*.google.hu/*"
          "*://*.google.ie/*"
          "*://*.google.im/*"
          "*://*.google.is/*"
          "*://*.google.it.ao/*"
          "*://*.google.it/*"
          "*://*.google.je/*"
          "*://*.google.jo/*"
          "*://*.google.kg/*"
          "*://*.google.ki/*"
          "*://*.google.kz/*"
          "*://*.google.la/*"
          "*://*.google.li/*"
          "*://*.google.lk/*"
          "*://*.google.lt/*"
          "*://*.google.lu/*"
          "*://*.google.lv/*"
          "*://*.google.md/*"
          "*://*.google.me/*"
          "*://*.google.mg/*"
          "*://*.google.mk/*"
          "*://*.google.mn/*"
          "*://*.google.ms/*"
          "*://*.google.mu/*"
          "*://*.google.mv/*"
          "*://*.google.mw/*"
          "*://*.google.nl/*"
          "*://*.google.no/*"
          "*://*.google.nr/*"
          "*://*.google.nu/*"
          "*://*.google.pl/*"
          "*://*.google.pn/*"
          "*://*.google.ps/*"
          "*://*.google.pt/*"
          "*://*.google.ro/*"
          "*://*.google.rs/*"
          "*://*.google.ru/*"
          "*://*.google.rw/*"
          "*://*.google.sc/*"
          "*://*.google.se/*"
          "*://*.google.sh/*"
          "*://*.google.si/*"
          "*://*.google.sk/*"
          "*://*.google.sm/*"
          "*://*.google.sn/*"
          "*://*.google.st/*"
          "*://*.google.td/*"
          "*://*.google.tg/*"
          "*://*.google.tk/*"
          "*://*.google.tl/*"
          "*://*.google.tm/*"
          "*://*.google.to/*"
          "*://*.google.tt/*"
          "*://*.google.vg/*"
          "*://*.google.vu/*"
          "*://*.google.ws/*"
          "*://*.vinted.com/*"
          "*://*.vinted.at/*"
          "*://*.vinted.be/*"
          "*://*.vinted.co.uk/*"
          "*://*.vinted.cz/*"
          "*://*.vinted.de/*"
          "*://*.vinted.dk/*"
          "*://*.vinted.ee/*"
          "*://*.vinted.es/*"
          "*://*.vinted.fi/*"
          "*://*.vinted.fr/*"
          "*://*.vinted.gr/*"
          "*://*.vinted.hr/*"
          "*://*.vinted.hu/*"
          "*://*.vinted.ie/*"
          "*://*.vinted.it/*"
          "*://*.vinted.lt/*"
          "*://*.vinted.lu/*"
          "*://*.vinted.lv/*"
          "*://*.vinted.nl/*"
          "*://*.vinted.pl/*"
          "*://*.vinted.pt/*"
          "*://*.vinted.ro/*"
          "*://*.vinted.se/*"
          "*://*.vinted.si/*"
          "*://*.vinted.sk/*"
          "*://*.rednote.com/*"
          "*://*.xiaohongshu.com/*"
          "*://web.whatsapp.com/*"
          "*://*.qwant.com/*"
          "*://*.sogou.com/*"
          "*://*.1x.com/*"
          "*://*.2gis.com/*"
          "*://*.2gis.ae/*"
          "*://*.2gis.az/*"
          "*://*.2gis.cl/*"
          "*://*.2gis.cz/*"
          "*://*.2gis.kg/*"
          "*://*.2gis.kz/*"
          "*://*.2gis.ru/*"
          "*://*.2gis.uz/*"
          "*://*.urbi-bh.com/*"
          "*://*.urbi-kw.com/*"
          "*://*.urbi-qa.com/*"
          "*://*.urbi-sa.com/*"
          "*://*.3dtotal.com/*"
          "*://*.500px.com/*"
          "*://*.8ch.net/*"
          "*://*.8kun.top/*"
          "*://9gag.com/*"
          "*://*.abola.pt/*"
          "*://stock.adobe.com/*"
          "*://*.airbnb.ae/*"
          "*://*.airbnb.am/*"
          "*://*.airbnb.at/*"
          "*://*.airbnb.az/*"
          "*://*.airbnb.ba/*"
          "*://*.airbnb.be/*"
          "*://*.airbnb.ca/*"
          "*://*.airbnb.cat/*"
          "*://*.airbnb.ch/*"
          "*://*.airbnb.cl/*"
          "*://*.airbnb.cn/*"
          "*://*.airbnb.co.cr/*"
          "*://*.airbnb.co.id/*"
          "*://*.airbnb.co.in/*"
          "*://*.airbnb.co.kr/*"
          "*://*.airbnb.co.nz/*"
          "*://*.airbnb.co.uk/*"
          "*://*.airbnb.co.ve/*"
          "*://*.airbnb.co.za/*"
          "*://*.airbnb.com.ar/*"
          "*://*.airbnb.com.au/*"
          "*://*.airbnb.com.bo/*"
          "*://*.airbnb.com.br/*"
          "*://*.airbnb.com.bz/*"
          "*://*.airbnb.com.co/*"
          "*://*.airbnb.com.ec/*"
          "*://*.airbnb.com.ee/*"
          "*://*.airbnb.com.gt/*"
          "*://*.airbnb.com.hk/*"
          "*://*.airbnb.com.hn/*"
          "*://*.airbnb.com.mt/*"
          "*://*.airbnb.com.my/*"
          "*://*.airbnb.com.ni/*"
          "*://*.airbnb.com.pa/*"
          "*://*.airbnb.com.pe/*"
          "*://*.airbnb.com.ph/*"
          "*://*.airbnb.com.py/*"
          "*://*.airbnb.com.ro/*"
          "*://*.airbnb.com.sg/*"
          "*://*.airbnb.com.sv/*"
          "*://*.airbnb.com.tr/*"
          "*://*.airbnb.com.tw/*"
          "*://*.airbnb.com.ua/*"
          "*://*.airbnb.com/*"
          "*://*.airbnb.cz/*"
          "*://*.airbnb.de/*"
          "*://*.airbnb.dk/*"
          "*://*.airbnb.es/*"
          "*://*.airbnb.fi/*"
          "*://*.airbnb.fr/*"
          "*://*.airbnb.gr/*"
          "*://*.airbnb.gy/*"
          "*://*.airbnb.hu/*"
          "*://*.airbnb.ie/*"
          "*://*.airbnb.is/*"
          "*://*.airbnb.it/*"
          "*://*.airbnb.jp/*"
          "*://*.airbnb.lt/*"
          "*://*.airbnb.lv/*"
          "*://*.airbnb.mx/*"
          "*://*.airbnb.nl/*"
          "*://*.airbnb.no/*"
          "*://*.airbnb.pl/*"
          "*://*.airbnb.pt/*"
          "*://*.airbnb.rs/*"
          "*://*.airbnb.ru/*"
          "*://*.airbnb.se/*"
          "*://*.airbnb.si/*"
          "*://*.taobao.com/*"
          "*://*.tmall.com/*"
          "*://*.aliexpress.com/*"
          "*://*.allegro.pl/*"
          "*://*.allocine.fr/*"
          "*://*.filmstarts.de/*"
          "*://*.sensacine.com/*"
          "*://*.amazon.com/*"
          "*://*.amazon.com.au/*"
          "*://*.amazon.com.br/*"
          "*://*.amazon.com.mx/*"
          "*://*.amazon.com.tr/*"
          "*://*.amazon.ae/*"
          "*://*.amazon.ca/*"
          "*://*.amazon.cn/*"
          "*://*.amazon.de/*"
          "*://*.amazon.eg/*"
          "*://*.amazon.es/*"
          "*://*.amazon.fr/*"
          "*://*.amazon.co.jp/*"
          "*://*.amazon.co.uk/*"
          "*://*.amazon.in/*"
          "*://*.amazon.it/*"
          "*://*.amazon.nl/*"
          "*://*.amazon.sg/*"
          "*://*.aminus3.com/*"
          "*://*.anichart.net/*"
          "*://*.anilist.co/*"
          "*://*.aol.com/*"
          "*://apps.apple.com/*"
          "*://books.apple.com/*"
          "*://music.apple.com/*"
          "*://*.artfol.co/*"
          "*://*.artlimited.net/*"
          "*://*.artsper.com/*"
          "*://*.artstation.com/*"
          "*://*.artuk.org/*"
          "*://*.asos.com/*"
          "*://*.asos.fr/*"
          "*://*.asos.de/*"
          "*://*.auscelebs.net/*"
          "*://*.badoo.com/*"
          "*://*.baidu.com/*"
          "*://*.bakashots.me/*"
          "*://*.behance.net/*"
          "*://*.bid416.com/*"
          "*://*.bidspotter.com/*"
          "*://*.bing.com/*"
          "*://*.engadget.com/*"
          "*://*.tuaw.com/*"
          "*://*.autoblog.it/*"
          "*://*.bebeblog.it/*"
          "*://*.benessereblog.it/*"
          "*://*.calcioblog.it/*"
          "*://*.cineblog.it/*"
          "*://*.deluxeblog.it/*"
          "*://*.ecoblog.it/*"
          "*://*.fashionblog.it/*"
          "*://*.gamesblog.it/*"
          "*://*.gossipblog.it/*"
          "*://*.gustoblog.it/*"
          "*://*.happyblog.it/*"
          "*://*.melablog.it/*"
          "*://*.motoblog.it/*"
          "*://*.motorsportblog.it/*"
          "*://*.ossblog.it/*"
          "*://*.pinkblog.it/*"
          "*://*.soundsblog.it/*"
          "*://*.travelblog.it/*"
          "*://*.tvblog.it/*"
          "*://*.bsky.app/*"
          "*://*.blu-ray.com/*"
          "*://*.bnf.fr/*"
          "*://*.boardgamegeek.com/*"
          "*://*.rpggeek.com/*"
          "*://*.videogamegeek.com/*"
          "*://*.bol.pt/*"
          "*://*.booking.com/*"
          "*://*.boredpanda.com/*"
          "*://*.search.brave.com/*"
          "*://*.cargurus.com/*"
          "*://*.carrefoursa.com/*"
          "*://casa.sapo.pt/*"
          "*://*.supercasa.pt/*"
          "*://*.catawiki.com/*"
          "*://*.celebs-place.com/*"
          "*://*.cgcookie.com/*"
          "*://chatgpt.com/*"
          "*://chat.openai.com/*"
          "*://*.choualbox.com/*"
          "*://*.cineserie.com/*"
          "*://*.civitai.com/*"
          "*://*.civitai.green/*"
          "*://*.civitai.red/*"
          "*://*.cnet.com/*"
          "*://*.continente.pt/*"
          "*://*.auchan.pt/*"
          "*://copainsdavant.linternaute.com/*"
          "*://*.cosmos.so/*"
          "*://*.craigslist.org/*"
          "*://*.custojusto.pt/*"
          "*://*.depositphotos.com/*"
          "*://*.derpibooru.org/*"
          "*://*.deviantart.com/*"
          "*://*.joindiaspora.com/*"
          "*://*.d3.ru/*"
          "*://*.dirty.ru/*"
          "*://*.dn.pt/*"
          "*://*.douban.com/*"
          "*://*.douyin.com/*"
          "*://*.dreamstime.com/*"
          "*://*.dribbble.com/*"
          "*://*.dropbox.com/*"
          "*://*.duitang.com/*"
          "*://*.e621.net/*"
          "*://*.e6ai.net/*"
          "*://*.e926.net/*"
          "*://danbooru.donmai.us/*"
          "*://*.ebay.at/*"
          "*://*.ebay.be/*"
          "*://*.ebay.ca/*"
          "*://*.ebay.ch/*"
          "*://*.ebay.co.th/*"
          "*://*.ebay.co.uk/*"
          "*://*.ebay.com.au/*"
          "*://*.ebay.com.hk/*"
          "*://*.ebay.com.my/*"
          "*://*.ebay.com.sg/*"
          "*://*.ebay.com.tw/*"
          "*://*.ebay.com/*"
          "*://*.ebay.de/*"
          "*://*.ebay.es/*"
          "*://*.ebay.fr/*"
          "*://*.ebay.ie/*"
          "*://*.ebay.in/*"
          "*://*.ebay.it/*"
          "*://*.ebay.nl/*"
          "*://*.ebay.ph/*"
          "*://*.ebay.pl/*"
          "*://*.ecranlarge.com/*"
          "*://*.eksisozluk.com/*"
          "*://*.erome.com/*"
          "*://*.escapistmagazine.com/*"
          "*://*.etejo.com/*"
          "*://*.etsy.com/*"
          "*://*.events-gallery.ch/*"
          "*://*.everystockphoto.com/*"
          "*://*.fab.com/*"
          "*://*.facebook.com/*"
          "*://*.fanart.tv/*"
          "*://*.fandom.com/*"
          "*://*.feedly.com/*"
          "*://*.fetlife.com/*"
          "*://*.figma.com/files/*"
          "*://*.filmin.pt/*"
          "*://*.filmin.es/*"
          "*://*.filmtwist.pt/*"
          "*://*.findagrave.com/*"
          "*://*.flickr.com/*"
          "*://*.flickr.net/*"
          "*://*.flipkart.com/*"
          "*://*.rottentomatoes.com/*"
          "*://*.fotki.com/*"
          "*://*.fotocommunity.com/*"
          "*://*.fotocommunity.de/*"
          "*://*.fotocommunity.es/*"
          "*://*.fotocommunity.fr/*"
          "*://*.fotocommunity.it/*"
          "*://*.free-images.com/*"
          "*://*.freeimage.host/*"
          "*://*.freepik.com/*"
          "*://*.freerangestock.com/*"
          "*://*.fubiz.net/*"
          "*://*.funnyjunk.com/*"
          "*://*.furaffinity.net/*"
          "*://*.furrynetwork.com/*"
          "*://*.galerie-sakura.com/*"
          "*://*.galerie9art.fr/*"
          "*://*.gameblog.fr/*"
          "*://archive.gamehistory.org/*"
          "*://*.gamekult.com/*"
          "*://*.gamespot.com/*"
          "*://*.deadspin.com/*"
          "*://*.gawker.com/*"
          "*://*.gizmodo.com/*"
          "*://*.gizmodo.de/*"
          "*://*.gizmodo.jp/*"
          "*://*.jalopnik.com/*"
          "*://*.jezebel.com/*"
          "*://*.kotaku.com/*"
          "*://*.lifehacker.com/*"
          "*://*.gcsurplus.ca/*"
          "*://gemini.google.com/*"
          "*://*.geograph.org/*"
          "*://*.geograph.org.uk/*"
          "*://*.geograph.org.gg/*"
          "*://*.geograph.ie/*"
          "*://*.hlipp.de/*"
          "*://*.gettyimages.ae/*"
          "*://*.gettyimages.at/*"
          "*://*.gettyimages.be/*"
          "*://*.gettyimages.ca/*"
          "*://*.gettyimages.ch/*"
          "*://*.gettyimages.cn/*"
          "*://*.gettyimages.co.cz/*"
          "*://*.gettyimages.co.jp/*"
          "*://*.gettyimages.co.nz/*"
          "*://*.gettyimages.co.uk/*"
          "*://*.gettyimages.com.au/*"
          "*://*.gettyimages.com.pl/*"
          "*://*.gettyimages.com/*"
          "*://*.gettyimages.de/*"
          "*://*.gettyimages.dk/*"
          "*://*.gettyimages.es/*"
          "*://*.gettyimages.fi/*"
          "*://*.gettyimages.fr/*"
          "*://*.gettyimages.ie/*"
          "*://*.gettyimages.in/*"
          "*://*.gettyimages.it/*"
          "*://*.gettyimages.nl/*"
          "*://*.gettyimages.no/*"
          "*://*.gettyimages.pt/*"
          "*://*.gettyimages.ru/*"
          "*://*.gettyimages.se/*"
          "*://gifbin.com/*"
          "*://*.giphy.com/*"
          "*://*.github.com/*"
          "*://*.gitlab.com/*"
          "*://mail.google.com/*"
          "*://*.gog.com/*"
          "*://*.goodreads.com/*"
          "*://drive.google.com/*"
          "*://docs.google.com/spreadsheets/*"
          "*://*.govdeals.com/*"
          "*://*.head-fi.org/*"
          "*://*.hejto.pl/*"
          "*://*.hibid.com/*"
          "*://*.homeexchange.com/*"
          "*://*.homeexchange.fr/*"
          "*://*.homeexchange.it/*"
          "*://*.huaban.com/*"
          "*://*.hupu.com/*"
          "*://*.hwzone.co.il/*"
          "*://*.idealista.com/*"
          "*://*.idealista.pt/*"
          "*://manager.co.th/*"
          "*://*.imageevent.com/*"
          "*://*.imdb.com/*"
          "*://*.imdb.de/*"
          "*://*.imdb.it/*"
          "*://*.imdb.es/*"
          "*://*.imdb.fr/*"
          "*://*.imdb.pt/*"
          "*://*.sic.pt/*"
          "*://*.sicnoticias.pt/*"
          "*://*.expresso.pt/*"
          "*://*.inkbunny.net/*"
          "*://*.inoreader.com/*"
          "*://*.instagram.com/*"
          "*://*.instructables.com/*"
          "*://*.iol.pt/*"
          "*://*.istockphoto.com/*"
          "*://*.iwara.tv/*"
          "*://*.jeuxvideo.com/*"
          "*://*.jeuxvideo.fr/*"
          "*://*.joemonster.org/*"
          "*://*.kleinanzeigen.de/*"
          "*://*.knowyourmeme.com/*"
          "*://*.kotnauction.com/*"
          "*://*.kununu.com/*"
          "*://*.la-croix.com/*"
          "*://*.last.fm/*"
          "*://*.lastfm.com.br/*"
          "*://*.lastfm.com.tr/*"
          "*://*.lastfm.de/*"
          "*://*.lastfm.es/*"
          "*://*.lastfm.fr/*"
          "*://*.lastfm.it/*"
          "*://*.lastfm.jp/*"
          "*://*.lastfm.pl/*"
          "*://*.lastfm.ru/*"
          "*://*.lastfm.se/*"
          "*://*.ldlc.com/*"
          "*://*.leboncoin.fr/*"
          "*://*.lemon8-app.com/*"
          "*://*.letterboxd.com/*"
          "*://*.loc.gov/*"
          "*://*.linkedin.com/*"
          "*://*.listal.com/*"
          "*://*.livechart.me/*"
          "*://*.lostfilm.info/*"
          "*://*.lostfilm.run/*"
          "*://*.lostfilm.tv/*"
          "*://*.lummi.ai/*"
          "*://*.maxsold.com/*"
          "*://*.cmjornal.pt/*"
          "*://*.record.pt/*"
          "*://*.sabado.pt/*"
          "*://*.flash.pt/*"
          "*://*.jornaldenegocios.pt/*"
          "*://*.maxima.pt/*"
          "*://*.meetup.com/*"
          "*://*.meiye.art/*"
          "*://*.metmuseum.org/*"
          "*://*.minds.com/*"
          "*://*.moddb.com/*"
          "*://*.indiedb.com/*"
          "*://*.modelmayhem.com/*"
          "*://*.monuments-nationaux.fr/*"
          "*://*.mubi.com/*"
          "*://*.musicme.com/*"
          "*://*.myanimelist.net/*"
          "*://*.myspace.com/*"
          "*://*.n11.com/*"
          "*://*.nasa.gov/*"
          "*://*.nature.com/*"
          "*://*.naver.com/*"
          "*://*.newegg.ca/*"
          "*://*.newegg.com/*"
          "*://*.nextdoor.com/*"
          "*://*.nexusmods.com/*"
          "*://*.nintendolife.com/*"
          "*://*.nofrag.com/*"
          "*://*.noticiasaominuto.com/*"
          "*://*.jn.pt/*"
          "*://*.ojogo.pt/*"
          "*://*.tsf.pt/*"
          "*://*.observador.pt/*"
          "*://*.okcupid.com/*"
          "*://*.olx.pt/*"
          "*://*.olx.bg/*"
          "*://*.olx.pl/*"
          "*://*.olx.ro/*"
          "*://*.olx.ua/*"
          "*://*.standvirtual.com/*"
          "*://*.imovirtual.com/*"
          "*://*.otomoto.pl/*"
          "*://*.otodom.pl/*"
          "*://*.autovit.ro/*"
          "*://*.storia.ro/*"
          "*://*.onzemondial.com/*"
          "*://*.opendata.hauts-de-seine.fr/*"
          "*://beryl-themes.org/*"
          "*://box-look.org/*"
          "*://gimpstuff.org/*"
          "*://gnome-look.org/*"
          "*://gtk-apps.org/*"
          "*://kde-apps.org/*"
          "*://kde-files.org/*"
          "*://kde-look.org/*"
          "*://linuxmint-art.org/*"
          "*://opendesktop.org/*"
          "*://ubuntu-art.org/*"
          "*://xfce-look.org/*"
          "*://opto.sic.pt/*"
          "*://*.otempo.com.br/*"
          "*://*.paheal.net/*"
          "*://*.pexels.com/*"
          "*://*.photo.net/*"
          "*://*.photo-forum.net/*"
          "*://*.photobucket.com/*"
          "*://*.photoforum.ru/*"
          "*://*.photopost.cz/*"
          "*://*.phys.org/*"
          "*://*.medicalxpress.com/*"
          "*://*.sciencex.com/*"
          "*://*.techxplore.com/*"
          "*://*.pic2.me/*"
          "*://*.picclick.at/*"
          "*://*.picclick.be/*"
          "*://*.picclick.ca/*"
          "*://*.picclick.ch/*"
          "*://*.picclick.co.uk/*"
          "*://*.picclick.com.au/*"
          "*://*.picclick.com/*"
          "*://*.picclick.de/*"
          "*://*.picclick.es/*"
          "*://*.picclick.fr/*"
          "*://*.picclick.ie/*"
          "*://*.picclick.it/*"
          "*://*.picclick.nl/*"
          "*://*.picsart.com/*"
          "*://*.picturepush.com/*"
          "*://*.pikwizard.com/*"
          "*://*.pinterest.ca/*"
          "*://*.pinterest.ch/*"
          "*://*.pinterest.co.in/*"
          "*://*.pinterest.co.kr/*"
          "*://*.pinterest.co.nz/*"
          "*://*.pinterest.co.uk/*"
          "*://*.pinterest.com.au/*"
          "*://*.pinterest.com.mx/*"
          "*://*.pinterest.com/*"
          "*://*.pinterest.cz/*"
          "*://*.pinterest.de/*"
          "*://*.pinterest.dk/*"
          "*://*.pinterest.es/*"
          "*://*.pinterest.fi/*"
          "*://*.pinterest.fr/*"
          "*://*.pinterest.ie/*"
          "*://*.pinterest.it/*"
          "*://*.pinterest.jp/*"
          "*://*.pinterest.nl/*"
          "*://*.pinterest.pt/*"
          "*://*.pinterest.ru/*"
          "*://*.pinterest.se/*"
          "*://*.pixabay.com/*"
          "*://*.fanbox.cc/*"
          "*://*.pixiv.net/*"
          "*://*.pixivision.net/*"
          "*://*.vroid.com/*"
          "*://*.pixnet.net/*"
          "*://*.plurk.com/*"
          "*://podcasts.apple.com/*"
          "*://*.pokellector.com/*"
          "*://*.polona.pl/*"
          "*://*.printables.com/*"
          "*://*.publicdomainpictures.net/*"
          "*://*.publico.pt/*"
          "*://*.quora.com/*"
          "*://*.radiocomercial.pt/*"
          "*://*.raindrop.io/*"
          "*://*.rakuten.co.jp/*"
          "*://*.rakuten.com/*"
          "*://*.ravelry.com/*"
          "*://*.reddit.com/*"
          "*://*.redgifs.com/*"
          "*://*.routard.com/*"
          "*://*.rr.pt/*"
          "*://*.rtp.pt/*"
          "*://*.rule34.xxx/*"
          "*://*.booru.org/*"
          "*://*.gelbooru.com/*"
          "*://*.mspabooru.com/*"
          "*://*.safebooru.org/*"
          "*://*.xbooru.com/*"
          "*://*.sankaku.app/*"
          "*://*.sapo.pt/*"
          "*://*.shein.com/*"
          "*://*.shopgoodwill.com/*"
          "*://*.slickdeals.net/*"
          "*://*.smugmug.com/*"
          "*://*.songkick.com/*"
          "*://*.spinchat.com/*"
          "*://*.spin.de/*"
          "*://*.spotify.com/*"
          "*://*.sspai.com/*"
          "*://*.stackoverflow.com/*"
          "*://*.startpage.com/*"
          "*://*.steamcommunity.com/*"
          "*://*.steampowered.com/*"
          "*://*.stern.de/*"
          "*://*.stocksnap.io/*"
          "*://*.tapas.io/*"
          "*://*.techradar.com/*"
          "*://*.temu.com/*"
          "*://*.tenor.com/*"
          "*://*.themoviedb.org/*"
          "*://*.thetvdb.com/*"
          "*://*.thingiverse.com/*"
          "*://*.threadless.com/*"
          "*://*.threads.com/*"
          "*://*.threads.net/*"
          "*://*.tipeee.com/*"
          "*://*.tnaflix.com/*"
          "*://*.trakt.tv/*"
          "*://*.tripadvisor.at/*"
          "*://*.tripadvisor.be/*"
          "*://*.tripadvisor.ca/*"
          "*://*.tripadvisor.ch/*"
          "*://*.tripadvisor.cl/*"
          "*://*.tripadvisor.cn/*"
          "*://*.tripadvisor.co.hu/*"
          "*://*.tripadvisor.co.id/*"
          "*://*.tripadvisor.co.il/*"
          "*://*.tripadvisor.co.kr/*"
          "*://*.tripadvisor.co.nz/*"
          "*://*.tripadvisor.co.uk/*"
          "*://*.tripadvisor.co.za/*"
          "*://*.tripadvisor.co/*"
          "*://*.tripadvisor.com.ar/*"
          "*://*.tripadvisor.com.au/*"
          "*://*.tripadvisor.com.br/*"
          "*://*.tripadvisor.com.eg/*"
          "*://*.tripadvisor.com.gr/*"
          "*://*.tripadvisor.com.hk/*"
          "*://*.tripadvisor.com.mx/*"
          "*://*.tripadvisor.com.my/*"
          "*://*.tripadvisor.com.pe/*"
          "*://*.tripadvisor.com.ph/*"
          "*://*.tripadvisor.com.sg/*"
          "*://*.tripadvisor.com.tr/*"
          "*://*.tripadvisor.com.tw/*"
          "*://*.tripadvisor.com.ve/*"
          "*://*.tripadvisor.com.vn/*"
          "*://*.tripadvisor.com/*"
          "*://*.tripadvisor.cz/*"
          "*://*.tripadvisor.de/*"
          "*://*.tripadvisor.dk/*"
          "*://*.tripadvisor.es/*"
          "*://*.tripadvisor.fi/*"
          "*://*.tripadvisor.fr/*"
          "*://*.tripadvisor.ie/*"
          "*://*.tripadvisor.in/*"
          "*://*.tripadvisor.it/*"
          "*://*.tripadvisor.jp/*"
          "*://*.tripadvisor.nl/*"
          "*://*.tripadvisor.pt/*"
          "*://*.tripadvisor.rs/*"
          "*://*.tripadvisor.ru/*"
          "*://*.tripadvisor.se/*"
          "*://*.tripadvisor.sk/*"
          "*://*.tshirthell.com/*"
          "*://*.tuchong.com/*"
          "*://*.twibooru.org/*"
          "*://*.x.com/*"
          "*://*.twitter.com/*"
          "*://*.uinotes.com/*"
          "*://*.unlimphotos.com/*"
          "*://*.unsplash.com/*"
          "*://*.defense.gov/*"
          "*://*.mil/*"
          "*://*.usbeketrica.com/*"
          "*://*.vero.co/*"
          "*://*.viedemerde.fr/*"
          "*://*.fmylife.com/*"
          "*://*.viewbug.com/*"
          "*://*.vk.com/*"
          "*://*.vkontakte.ru/*"
          "*://*.vox.com/*"
          "*://*.vsco.co/*"
          "*://*.wallapop.com/*"
          "*://*.wallhaven.cc/*"
          "*://*.weasyl.com/*"
          "*://*.weibo.com/*"
          "*://*.weidian.com/*"
          "*://*.wikifeet.com/*"
          "*://*.wikifeetx.com/*"
          "*://*.wildcritters.ws/*"
          "*://*.wired.com/*"
          "*://*.wireimage.co.in/*"
          "*://*.wireimage.com.au/*"
          "*://*.wireimage.com.pt/*"
          "*://*.wireimage.com/*"
          "*://*.wireimage.de/*"
          "*://*.wireimage.es/*"
          "*://*.wireimage.fr/*"
          "*://*.wireimage.it/*"
          "*://*.wireimage.jp/*"
          "*://*.wireimage.se/*"
          "*://*.wook.pt/*"
          "*://*.bertrand.pt/*"
          "*://*.wookmark.com/*"
          "*://*.woot.com/*"
          "*://*.worldatlas.com/*"
          "*://*.worten.pt/*"
          "*://*.wykop.pl/*"
          "*://*.xing.com/*"
          "*://*.search.yahoo.com/*"
          "*://*.search.yahoo.co.jp/*"
          "*://*.yam.com/*"
          "*://*.ya.ru/*"
          "*://*.yandex.be/*"
          "*://*.yandex.ca/*"
          "*://*.yandex.ch/*"
          "*://*.yandex.cl/*"
          "*://*.yandex.cn/*"
          "*://*.yandex.co.hu/*"
          "*://*.yandex.co.id/*"
          "*://*.yandex.co.il/*"
          "*://*.yandex.co.kr/*"
          "*://*.yandex.co.nz/*"
          "*://*.yandex.co.uk/*"
          "*://*.yandex.co.za/*"
          "*://*.yandex.co/*"
          "*://*.yandex.com.ar/*"
          "*://*.yandex.com.au/*"
          "*://*.yandex.com.br/*"
          "*://*.yandex.com.eg/*"
          "*://*.yandex.com.gr/*"
          "*://*.yandex.com.hk/*"
          "*://*.yandex.com.mx/*"
          "*://*.yandex.com.my/*"
          "*://*.yandex.com.pe/*"
          "*://*.yandex.com.ph/*"
          "*://*.yandex.com.sg/*"
          "*://*.yandex.com.tr/*"
          "*://*.yandex.com.tw/*"
          "*://*.yandex.com.ve/*"
          "*://*.yandex.com.vn/*"
          "*://*.yandex.com/*"
          "*://*.yandex.cz/*"
          "*://*.yandex.de/*"
          "*://*.yandex.dk/*"
          "*://*.yandex.es/*"
          "*://*.yandex.fi/*"
          "*://*.yandex.fr/*"
          "*://*.yandex.ie/*"
          "*://*.yandex.in/*"
          "*://*.yandex.it/*"
          "*://*.yandex.jp/*"
          "*://*.yandex.net/*"
          "*://*.yandex.nl/*"
          "*://*.yandex.pt/*"
          "*://*.yandex.rs/*"
          "*://*.yandex.ru/*"
          "*://*.yandex.se/*"
          "*://*.yandex.sk/*"
          "*://*.yandex.ua/*"
          "*://*.yelp.ae/*"
          "*://*.yelp.at/*"
          "*://*.yelp.be/*"
          "*://*.yelp.ca/*"
          "*://*.yelp.ch/*"
          "*://*.yelp.cn/*"
          "*://*.yelp.co.cz/*"
          "*://*.yelp.co.jp/*"
          "*://*.yelp.co.nz/*"
          "*://*.yelp.co.uk/*"
          "*://*.yelp.com.au/*"
          "*://*.yelp.com.pl/*"
          "*://*.yelp.com/*"
          "*://*.yelp.de/*"
          "*://*.yelp.dk/*"
          "*://*.yelp.es/*"
          "*://*.yelp.fi/*"
          "*://*.yelp.fr/*"
          "*://*.yelp.ie/*"
          "*://*.yelp.in/*"
          "*://*.yelp.it/*"
          "*://*.yelp.nl/*"
          "*://*.yelp.no/*"
          "*://*.yelp.pt/*"
          "*://*.yelp.ru/*"
          "*://*.yelp.se/*"
          "*://*.yupoo.com/*"
          "*://*.zenfolio.com/*"
          "*://*.zhihu.com/*"
          "*://*.zinio.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "hulu-ad-blocker" = buildMozillaXpiAddon {
      pname = "hulu-ad-blocker";
      version = "1.0.0";
      addonId = "{a1541a5e-68f8-480d-8f10-784f93079060}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3933295/hulu_ad_blocker_firefox-1.0.0.xpi";
      sha256 = "c741eeac7c8f13af4bb5d5fdafa0b4f7f90d137f5604d28b03ad344832e2ab1d";
      meta = with lib;
      {
        homepage = "https://www.huluadblocker.com";
        description = "Block All Hulu Ads, Stream Freely!";
        license = licenses.mpl20;
        mozPermissions = [ "https://*/*" "http://*/*" ];
        platforms = platforms.all;
      };
    };
    "humble-new-tab" = buildMozillaXpiAddon {
      pname = "humble-new-tab";
      version = "1.26.2";
      addonId = "{bb9cfae3-9ac6-4c72-b90b-71814ab7d789}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4511933/humble_new_tab-1.26.2.xpi";
      sha256 = "c4708739bc3556a86a04b4d70e4d085326b69750dfb51aca32b7f38c0e444eff";
      meta = with lib;
      {
        homepage = "https://github.com/ibillingsley/HumbleNewTabPage";
        description = "Redesigned new tab page featuring your bookmarks, most visited, recently closed, and weather in a custom layout.";
        license = licenses.mit;
        mozPermissions = [ "bookmarks" "topSites" "tabs" "sessions" ];
        platforms = platforms.all;
      };
    };
    "hyperchat" = buildMozillaXpiAddon {
      pname = "hyperchat";
      version = "4.0.3";
      addonId = "{14a15c41-13f4-498e-986c-7f00435c4d00}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5297571/hyperchat-4.0.3.xpi";
      sha256 = "86392fdd1a2a2641c3349431bee8a6f1041aa5b9212ccfd596517f7e9e346e79";
      meta = with lib;
      {
        homepage = "https://livetl.app/hyperchat/";
        description = "Improved YouTube chat with CPU/RAM optimizations, customization options, and cutting-edge features!";
        license = licenses.gpl3;
        mozPermissions = [
          "storage"
          "https://www.youtube.com/live_chat*"
          "https://www.youtube.com/live_chat_replay*"
          "https://studio.youtube.com/live_chat*"
          "https://studio.youtube.com/live_chat_replay*"
          "https://www.youtube.com/embed/hyperchat_embed?*"
        ];
        platforms = platforms.all;
      };
    };
    "i-auto-fullscreen" = buildMozillaXpiAddon {
      pname = "i-auto-fullscreen";
      version = "2.0.4";
      addonId = "{809d8a54-1e2d-4fbb-81b4-36ff597b225f}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3853680/i_auto_fullscreen-2.0.4.xpi";
      sha256 = "7e5c9895eac6dac3b1e852e7bc5408b28b559dff9fd26de620157ab7e432169f";
      meta = with lib;
      {
        homepage = "https://github.com/insiderser/AutoFullscreen/";
        description = "Open all Firefox windows in full screen mode";
        license = licenses.mit;
        mozPermissions = [];
        platforms = platforms.all;
      };
    };
    "i-dont-care-about-cookies" = buildMozillaXpiAddon {
      pname = "i-dont-care-about-cookies";
      version = "3.5.0";
      addonId = "jid1-KKzOGWgsW3Ao4Q@jetpack";
      url = "https://addons.mozilla.org/firefox/downloads/file/4202634/i_dont_care_about_cookies-3.5.0.xpi";
      sha256 = "4de284454217fc4bee0744fb0aad8e0e10fa540dc03251013afc3ee4c20e49b0";
      meta = with lib;
      {
        homepage = "https://www.i-dont-care-about-cookies.eu/";
        description = "Get rid of cookie warnings from almost all websites!";
        license = licenses.gpl3;
        mozPermissions = [
          "tabs"
          "storage"
          "http://*/*"
          "https://*/*"
          "notifications"
          "webRequest"
          "webRequestBlocking"
          "webNavigation"
        ];
        platforms = platforms.all;
      };
    };
    "i2p-in-private-browsing" = buildMozillaXpiAddon {
      pname = "i2p-in-private-browsing";
      version = "2.8.2";
      addonId = "i2ppb@eyedeekay.github.io";
      url = "https://addons.mozilla.org/firefox/downloads/file/4441161/i2p_in_private_browsing-2.8.2.xpi";
      sha256 = "6a81e998f3cf37d4a606175c8e5e7c3b0ab3b12c48473956caa9726ddc3f0438";
      meta = with lib;
      {
        homepage = "https://github.com/eyedeekay/i2psetproxy.js";
        description = "Uses Container Tabs to set up a browser to use I2P conveniently and safely by setting up an I2P-powered Private Browsing mode, inspired by the similar feature in Brave. Requires an I2P router on the host system.";
        license = licenses.mit;
        mozPermissions = [
          "theme"
          "alarms"
          "browsingData"
          "bookmarks"
          "contextMenus"
          "management"
          "notifications"
          "proxy"
          "privacy"
          "storage"
          "webNavigation"
          "webRequest"
          "webRequestBlocking"
          "contextualIdentities"
          "cookies"
          "history"
          "tabs"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "iina-open-in-mpv" = buildMozillaXpiAddon {
      pname = "iina-open-in-mpv";
      version = "2.4.3";
      addonId = "{d66c8515-1e0d-408f-82ee-2682f2362726}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4415443/iina_open_in_mpv-2.4.3.xpi";
      sha256 = "8289779568ce6a432c0d8f900d5b52e92d0f8659188531057900591356900d39";
      meta = with lib;
      {
        homepage = "https://github.com/Baldomo/open-in-mpv";
        description = "Open videos and audio files in the mpv player and other compatible players.";
        license = licenses.gpl3;
        mozPermissions = [
          "tabs"
          "activeTab"
          "contextMenus"
          "storage"
          "scripting"
        ];
        platforms = platforms.all;
      };
    };
    "image-block" = buildMozillaXpiAddon {
      pname = "image-block";
      version = "5.1resigned1";
      addonId = "imageblock@hemantvats.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/4270226/image_block-5.1resigned1.xpi";
      sha256 = "98e67aa565a22a9fecba5c3a185d221bf81f41c69b813797a8c6ed5a4ed3c17a";
      meta = with lib;
      {
        homepage = "http://hemantvats.com/image-block/";
        description = "Image Block adds a toggle button that conditionally blocks/allows loading of images on webpages. Blocking images results in faster browsing, especially helpful on handheld devices or slower connections.";
        license = licenses.lgpl21;
        mozPermissions = [ "webRequest" "webRequestBlocking" "<all_urls>" ];
        platforms = platforms.all;
      };
    };
    "image-max-url" = buildMozillaXpiAddon {
      pname = "image-max-url";
      version = "2026.11.0";
      addonId = "maxurl@qsniyg";
      url = "https://addons.mozilla.org/firefox/downloads/file/5218243/image_max_url-2026.11.0.xpi";
      sha256 = "ec182d6ee79af51984f33aac2dd4ea426a2dd23b142ffacf2698c945b8ddf670";
      meta = with lib;
      {
        homepage = "https://qsniyg.github.io/maxurl/";
        description = "Finds larger/original versions of images (supporting 11,000+ websites), including a powerful media popup feature";
        license = licenses.asl20;
        mozPermissions = [
          "storage"
          "cookies"
          "webRequest"
          "webRequestBlocking"
          "contextMenus"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "image-search-options" = buildMozillaXpiAddon {
      pname = "image-search-options";
      version = "3.0.12";
      addonId = "{4a313247-8330-4a81-948e-b79936516f78}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3059971/image_search_options-3.0.12.xpi";
      sha256 = "1fbdd8597fc32b1be11302a958ea3ba2b010edcfeb432c299637b2c58c6fd068";
      meta = with lib;
      {
        homepage = "http://saucenao.com/";
        description = "A customizable reverse image search tool that conveniently presents a variety of top image search engines.";
        license = licenses.mpl11;
        mozPermissions = [
          "storage"
          "contextMenus"
          "activeTab"
          "tabs"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "imagus" = buildMozillaXpiAddon {
      pname = "imagus";
      version = "0.9.8.74";
      addonId = "{00000f2a-7cde-4f20-83ed-434fcb420d71}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3547888/imagus-0.9.8.74.xpi";
      sha256 = "2b754aa4fca1c99e86d7cdc6d8395e534efd84c394d5d62a1653f9ed519f384e";
      meta = with lib;
      {
        homepage = "https://tiny.cc/Imagus";
        description = "With a simple mouse-over you can enlarge images and display images/videos from links.";
        license = {
          shortName = "allrightsreserved";
          fullName = "All Rights Reserved";
          url = "https://en.wikipedia.org/w/index.php?title=All_rights_reserved&oldid=1101263186";
          free = false;
        };
        mozPermissions = [
          "*://*/*"
          "downloads"
          "history"
          "storage"
          "<all_urls>"
          "https://*/search*"
          "https://duckduckgo.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "imagus-mod" = buildMozillaXpiAddon {
      pname = "imagus-mod";
      version = "0.10.15";
      addonId = "{6833a9cb-d329-4d96-a062-76b1b663cd2c}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4170790/imagus_mod-0.10.15.xpi";
      sha256 = "9a3e5f5cec70350c7f4b53721a3d7e8515b50c9eb39b2936eea5c132273f1d72";
      meta = with lib;
      {
        homepage = "https://github.com/TheFantasticWarrior/chrome-extension-imagus";
        description = "With a simple mouse-over you can enlarge and display images/videos from links. Now with optional permissions, more features.";
        license = licenses.bsd2;
        mozPermissions = [
          "*://*/*"
          "storage"
          "menus"
          "<all_urls>"
          "https://*/search*"
          "https://duckduckgo.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "immersive-translate" = buildMozillaXpiAddon {
      pname = "immersive-translate";
      version = "1.36.7";
      addonId = "{5efceaa7-f3a2-4e59-a54b-85319448e305}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5467360/immersive_translate-1.36.7.xpi";
      sha256 = "d25d5d2f82ff61eb9005eab07979f50c8df013abe9cdf7251f6fc303696a4746";
      meta = with lib;
      {
        homepage = "https://immersivetranslate.com";
        description = "Translate Website, Translate PDF &amp; Epub eBook, Translate Manga/Picture , Translate Video Subtitles in Bilingual";
        license = {
          shortName = "immersive-translate";
          fullName = "End-User License Agreement for Immersive Translate";
          url = "https://addons.mozilla.org/en-US/firefox/addon/immersive-translate/eula/";
          free = false;
        };
        knownVulnerabilities = [
          "Information leakage, see https://www.binance.com/en/square/post/28079094872802"
        ];
        mozPermissions = [
          "<all_urls>"
          "storage"
          "activeTab"
          "contextMenus"
          "webRequest"
          "webRequestBlocking"
          "file:///*"
          "*://*/*"
        ];
        platforms = platforms.all;
      };
    };
    "improved-tube" = buildMozillaXpiAddon {
      pname = "improved-tube";
      version = "4.2402";
      addonId = "{3c6bf0cc-3ae2-42fb-9993-0d33104fdcaf}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5201248/youtube_addon-4.2402.xpi";
      sha256 = "2fad9d5e3248e448eddbe8bf19f1aa08e59a37aeb14c4c92f0cd44410758c360";
      meta = with lib;
      {
        homepage = "https://github.com/code4charity/YouTube-Extension/";
        description = "Youtube Extension. Powerful but lightweight. Enrich your Youtube and content selection. Make YouTube tidy and smart! (Layout, Filters, Shortcuts, Playlist)";
        license = {
          shortName = "improved-tube";
          fullName = "ImprovedTube License";
          url = "https://github.com/code-charity/youtube/blob/master/LICENSE";
          free = false;
        };
        mozPermissions = [
          "contextMenus"
          "storage"
          "unlimitedStorage"
          "https://www.youtube.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "impulse-blocker" = buildMozillaXpiAddon {
      pname = "impulse-blocker";
      version = "1.5.0";
      addonId = "{3a7ab27c-6a20-4d24-9fda-5e38f8992556}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5326895/impulse_blocker-1.5.0.xpi";
      sha256 = "1bf156e0bdf963e4b5e436e04f854fb21b737b6c470a54af95c92995470035fe";
      meta = with lib;
      {
        homepage = "https://github.com/raicem/impulse-blocker";
        description = "Block distracting websites. Just list the sites you want Impulse Blocker to pause or completely avoid.";
        license = licenses.mit;
        mozPermissions = [
          "<all_urls>"
          "webRequest"
          "webRequestBlocking"
          "storage"
          "tabs"
        ];
        platforms = platforms.all;
      };
    };
    "incognito-normal" = buildMozillaXpiAddon {
      pname = "incognito-normal";
      version = "1.2.1resigned1";
      addonId = "@incognitonormal";
      url = "https://addons.mozilla.org/firefox/downloads/file/4277691/incognito_normal-1.2.1resigned1.xpi";
      sha256 = "210270aadc1e3228919de46fafb8fdd74ccd3b3a5e436325ade052c0c7b027d1";
      meta = with lib;
      {
        description = "Quickly switch current tab, link or search text to Google from incognito window to normal window, or vice versa.";
        license = licenses.mpl20;
        mozPermissions = [ "tabs" "contextMenus" ];
        platforms = platforms.all;
      };
    };
    "indie-wiki-buddy" = buildMozillaXpiAddon {
      pname = "indie-wiki-buddy";
      version = "4.0.1";
      addonId = "{cb31ec5d-c49a-4e5a-b240-16c767444f62}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5057371/indie_wiki_buddy-4.0.1.xpi";
      sha256 = "3b4b804391e9c9ffc62da11299720f887c829220d05393c67392ef6c81407c42";
      meta = with lib;
      {
        homepage = "https://getindie.wiki/";
        description = "Helping you discover quality, independent wikis!\n\nWhen visiting a Fandom wiki, Indie Wiki Buddy redirects or alerts you of independent alternatives. It also filters search engine results. BreezeWiki is also supported, to reduce clutter on Fandom.";
        license = licenses.mit;
        mozPermissions = [
          "alarms"
          "storage"
          "webRequest"
          "notifications"
          "scripting"
          "https://*.fandom.com/*"
          "https://*.fextralife.com/*"
          "https://*.neoseeker.com/*"
          "https://breezewiki.com/*"
          "https://www.google.com/search*"
        ];
        platforms = platforms.all;
      };
    };
    "infy-scroll" = buildMozillaXpiAddon {
      pname = "infy-scroll";
      version = "10";
      addonId = "infy-scroll@webextensions";
      url = "https://addons.mozilla.org/firefox/downloads/file/4795234/infy_scroll-10.xpi";
      sha256 = "6cb50a6dc86fb7bbccd4971e78fa6cada8bf4d71c6fec5d1ddef0c7ed5ab8219";
      meta = with lib;
      {
        description = "Add customized infinite scrolling to websites and auto load the next page. Supports the AutoPagerize and InfyScroll Databases.";
        license = {
          shortName = "allrightsreserved";
          fullName = "All Rights Reserved";
          url = "https://en.wikipedia.org/w/index.php?title=All_rights_reserved&oldid=1101263186";
          free = false;
        };
        mozPermissions = [
          "activeTab"
          "contextMenus"
          "scripting"
          "storage"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "inkah" = buildMozillaXpiAddon {
      pname = "inkah";
      version = "1.0.43";
      addonId = "{de5bbbad-7c53-468e-9d8d-9d737cf5ba81}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4042120/inkah-1.0.43.xpi";
      sha256 = "1288b01b67be6bd6930fb45b969ece86547bc696619754911f4183b5daa05d5a";
      meta = with lib;
      {
        homepage = "https://www.inkah.com";
        description = "Look up Chinese &amp; Korean words. Split sentences into their individual words. Learn while browsing the web by hovering words and learn from Youtube and Netflix with double subtitles.";
        license = {
          shortName = "inkah";
          fullName = "Inkah Terms of Service";
          url = "https://www.inkah.com/terms-of";
          free = false;
        };
        mozPermissions = [ "storage" "tabs" "<all_urls>" ];
        platforms = platforms.all;
      };
    };
    "inlinedisposition-reloaded" = buildMozillaXpiAddon {
      pname = "inlinedisposition-reloaded";
      version = "2.0.2resigned1";
      addonId = "{914d3a0b-6982-4e58-9a60-2e5d6cf6b09b}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4270510/inlinedisposition_reloaded-2.0.2resigned1.xpi";
      sha256 = "e24ee1a7e143925df0f9d58cd74f72bd6bb6a36fea15406158d5cb909d3b3a98";
      meta = with lib;
      {
        description = "InlineDisposition Reloaded changes the disposition type of \"Content-Disposition\" response headers from \"attachment\" and \"file\" to \"inline\"";
        license = licenses.mpl20;
        mozPermissions = [ "webRequest" "webRequestBlocking" "<all_urls>" ];
        platforms = platforms.all;
      };
    };
    "instagram-video-control" = buildMozillaXpiAddon {
      pname = "instagram-video-control";
      version = "1.9.5";
      addonId = "{a831defa-a6c9-4ca9-9593-9ccaf98462d9}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5208646/instagram_video_control-1.9.5.xpi";
      sha256 = "ae43a1428f716b898978bdd595d2f3d98ad0e8563251a122e27d2a961a96a461";
      meta = with lib;
      {
        homepage = "https://github.com/Arcus92/instagram-video-control/";
        description = "Adds volume and play controls to Instagram videos.";
        license = licenses.mit;
        mozPermissions = [ "storage" "*://*.instagram.com/*" ];
        platforms = platforms.all;
      };
    };
    "instapaper-official" = buildMozillaXpiAddon {
      pname = "instapaper-official";
      version = "3.1.3";
      addonId = "{d0210f13-a970-4f1e-8322-0f76ec80adde}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4381949/instapaper_official-3.1.3.xpi";
      sha256 = "ce344ecddaf1e894b628345b909224b4120528d94844d6ef10abdbdd88b43ba1";
      meta = with lib;
      {
        description = "Instapaper is a simple tool for saving web pages to read later on your iPhone, iPad, Android, computer, or Kindle. The Instapaper browser extension may be used to save the current page directly into your Instapaper account.";
        license = {
          shortName = "allrightsreserved";
          fullName = "All Rights Reserved";
          url = "https://en.wikipedia.org/w/index.php?title=All_rights_reserved&oldid=1101263186";
          free = false;
        };
        mozPermissions = [
          "storage"
          "activeTab"
          "contextMenus"
          "http://*/*"
          "https://*/*"
          "http://twitter.com/*"
          "https://twitter.com/*"
          "http://x.com/*"
          "https://x.com/*"
          "https://news.ycombinator.com/*"
          "https://lobste.rs/*"
        ];
        platforms = platforms.all;
      };
    };
    "ipfs-companion" = buildMozillaXpiAddon {
      pname = "ipfs-companion";
      version = "3.4.0";
      addonId = "ipfs-firefox-addon@lidel.org";
      url = "https://addons.mozilla.org/firefox/downloads/file/4912161/ipfs_companion-3.4.0.xpi";
      sha256 = "2bb5e807643b337e15a9e79ac8be2625332c8260e508f4ddd86b0ac29e9f9d51";
      meta = with lib;
      {
        homepage = "https://github.com/ipfs/ipfs-companion";
        description = "Connect your browser to a local Kubo IPFS node";
        license = licenses.cc0;
        mozPermissions = [
          "alarms"
          "idle"
          "tabs"
          "notifications"
          "proxy"
          "storage"
          "unlimitedStorage"
          "contextMenus"
          "clipboardWrite"
          "webNavigation"
          "webRequest"
          "webRequestBlocking"
        ];
        platforms = platforms.all;
      };
    };
    "ipvfoo" = buildMozillaXpiAddon {
      pname = "ipvfoo";
      version = "2.34";
      addonId = "ipvfoo@pmarks.net";
      url = "https://addons.mozilla.org/firefox/downloads/file/4927674/ipvfoo-2.34.xpi";
      sha256 = "2f0aa20c09e66c5b40a848795875632413817053c37558b7bc17806dc0a4c012";
      meta = with lib;
      {
        homepage = "https://github.com/pmarks-net/ipvfoo";
        description = "Display the server IP address, with a realtime summary of IPv4, IPv6, and HTTPS information across all page elements.";
        license = licenses.asl20;
        mozPermissions = [
          "contextMenus"
          "storage"
          "webNavigation"
          "webRequest"
        ];
        platforms = platforms.all;
      };
    };
    "istilldontcareaboutcookies" = buildMozillaXpiAddon {
      pname = "istilldontcareaboutcookies";
      version = "1.1.9";
      addonId = "idcac-pub@guus.ninja";
      url = "https://addons.mozilla.org/firefox/downloads/file/4637154/istilldontcareaboutcookies-1.1.9.xpi";
      sha256 = "42922f61cfc53e2103e492ddbe5736caf503d9dad4a88690efc4c64dac10d5c7";
      meta = with lib;
      {
        homepage = "https://github.com/OhMyGuus/I-Dont-Care-About-Cookies";
        description = "Community version of the popular extension \"I don't care about cookies\"  \n\nhttps://github.com/OhMyGuus/I-Dont-Care-About-Cookies";
        license = licenses.gpl3;
        mozPermissions = [
          "tabs"
          "storage"
          "http://*/*"
          "https://*/*"
          "notifications"
          "webRequest"
          "webRequestBlocking"
          "webNavigation"
        ];
        platforms = platforms.all;
      };
    };
    "jabref" = buildMozillaXpiAddon {
      pname = "jabref";
      version = "3.2.3";
      addonId = "@jabfox";
      url = "https://addons.mozilla.org/firefox/downloads/file/5193414/jabref-3.2.3.xpi";
      sha256 = "cd12c5e5330a453497fe6396ee231b40b74894d8ee0417b825173050c3443be1";
      meta = with lib;
      {
        homepage = "http://www.jabref.org/";
        description = "Browser extension for users of the bibliographic reference manager JabRef.\nIt automatically identifies and extracts bibliographic information on websites and sends them to JabRef with one click.";
        license = licenses.agpl3Plus;
        mozPermissions = [
          "scripting"
          "activeTab"
          "tabs"
          "storage"
          "nativeMessaging"
          "downloads"
          "webRequest"
          "declarativeNetRequest"
        ];
        platforms = platforms.all;
      };
    };
    "javascript-restrictor" = buildMozillaXpiAddon {
      pname = "javascript-restrictor";
      version = "0.27";
      addonId = "jsr@javascriptrestrictor";
      url = "https://addons.mozilla.org/firefox/downloads/file/5441883/javascript_restrictor-0.27.xpi";
      sha256 = "d3781b12a306a2f9817765e6969c9e4fc679410c00fbaf9c9290a20b96aea234";
      meta = with lib;
      {
        homepage = "https://jshelter.org";
        description = "JShelter controls the APIs provided by the browser. The goal is to improve the privacy and security of the user running the extension.";
        license = licenses.gpl3;
        mozPermissions = [
          "storage"
          "tabs"
          "webRequest"
          "webRequestBlocking"
          "webNavigation"
          "dns"
          "<all_urls>"
          "notifications"
        ];
        platforms = platforms.all;
      };
    };
    "joplin-web-clipper" = buildMozillaXpiAddon {
      pname = "joplin-web-clipper";
      version = "2.11.2";
      addonId = "{8419486a-54e9-11e8-9401-ac9e17909436}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4094039/joplin_web_clipper-2.11.2.xpi";
      sha256 = "ed95819cd4ecab2c6d002debba8c333a7646274a51d4cf9b9da4a0385cb91a24";
      meta = with lib;
      {
        homepage = "https://joplinapp.org";
        description = "Capture and save web pages and screenshots from your browser to Joplin. The Joplin application is required to get this extension working - https://joplinapp.org";
        license = licenses.mit;
        mozPermissions = [
          "activeTab"
          "tabs"
          "http://*/"
          "https://*/"
          "<all_urls>"
          "storage"
        ];
        platforms = platforms.all;
      };
    };
    "js-search-extension" = buildMozillaXpiAddon {
      pname = "js-search-extension";
      version = "0.1";
      addonId = "{479ec4ee-fd16-4f95-b172-dd39fbd921ad}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3718212/js_search_extension-0.1.xpi";
      sha256 = "07d68e168d7137434cf5096efed581daa836a31096b0ca3f39a76a58e08b3ff5";
      meta = with lib;
      {
        homepage = "https://js.extension.sh";
        description = "The ultimate search extension for Javascript!";
        mozPermissions = [ "tabs" ];
        platforms = platforms.all;
      };
    };
    "jump-cutter" = buildMozillaXpiAddon {
      pname = "jump-cutter";
      version = "1.32.2";
      addonId = "jump-cutter@example.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/4679211/jump_cutter-1.32.2.xpi";
      sha256 = "6de8ac10b327ea0817d1742cd07ef3e964b5afcf960cb128ede163ba4323c474";
      meta = with lib;
      {
        description = "Watch videos up to 2x faster by automatically skipping long pauses between sentences";
        license = licenses.agpl3Plus;
        mozPermissions = [ "storage" "scripting" "http://*/*" "https://*/*" ];
        platforms = platforms.all;
      };
    };
    "justdeleteme" = buildMozillaXpiAddon {
      pname = "justdeleteme";
      version = "1.7.0";
      addonId = "{6f54ad3f-042f-408f-8f06-ab631fe1a64f}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4818989/justdeleteme-1.7.0.xpi";
      sha256 = "cfd6a754ec2780f8b0cfb7c4f86cfb283236caf5bfa155a98d27b61d00c93804";
      meta = with lib;
      {
        description = "JustDeleteMe.xyz extension for Firefox-based browsers.";
        license = licenses.mit;
        mozPermissions = [ "activeTab" "<all_urls>" "webNavigation" ];
        platforms = platforms.all;
      };
    };
    "kagi-privacy-pass" = buildMozillaXpiAddon {
      pname = "kagi-privacy-pass";
      version = "1.0.13";
      addonId = "privacypass@kagi.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5076327/kagi_privacy_pass-1.0.13.xpi";
      sha256 = "74cfe0ed0171371934ca061be030f66800b2f3e367c9553d771cfabfad8b61af";
      meta = with lib;
      {
        homepage = "https://kagi.com";
        description = "Enables use of Privacy Pass to authenticate with Kagi Search.";
        license = licenses.mit;
        mozPermissions = [
          "declarativeNetRequestWithHostAccess"
          "storage"
          "alarms"
          "webRequest"
          "webRequestBlocking"
          "cookies"
        ];
        platforms = platforms.all;
      };
    };
    "kagi-search" = buildMozillaXpiAddon {
      pname = "kagi-search";
      version = "0.7.8";
      addonId = "search@kagi.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5244301/kagi_search_for_firefox-0.7.8.xpi";
      sha256 = "8ef7beb36edecbac778cfb20cb630ce4fb28e67661db0367a06b6726759e9430";
      meta = with lib;
      {
        homepage = "https://kagi.com";
        description = "Add Kagi as an option for your default search engine and automatically log in to Kagi in private windows.";
        license = licenses.mit;
        mozPermissions = [
          "cookies"
          "declarativeNetRequestWithHostAccess"
          "webRequest"
          "storage"
          "contextMenus"
        ];
        platforms = platforms.all;
      };
    };
    "kagi-translate" = buildMozillaXpiAddon {
      pname = "kagi-translate";
      version = "0.1.12";
      addonId = "{bd6be57d-91d7-41d2-b61d-3ba20f7942e5}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5187504/kagi_translate-0.1.12.xpi";
      sha256 = "75efc2ca91d7176c4d52deae7e0c1da2d07bea6c1f22f71045cd40382bd3245c";
      meta = with lib;
      {
        homepage = "https://kagi.com";
        description = "Translate text and webpages directly in your browser using Kagi's private translation engine. No tracking, no data collection.";
        license = {
          shortName = "allrightsreserved";
          fullName = "All Rights Reserved";
          url = "https://en.wikipedia.org/w/index.php?title=All_rights_reserved&oldid=1101263186";
          free = false;
        };
        mozPermissions = [
          "storage"
          "alarms"
          "contextMenus"
          "cookies"
          "scripting"
          "notifications"
          "webNavigation"
          "https://*/*"
          "http://*/*"
          "*://*/*"
          "*://www.youtube.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "karakeep" = buildMozillaXpiAddon {
      pname = "karakeep";
      version = "1.2.14";
      addonId = "addon@karakeep.app";
      url = "https://addons.mozilla.org/firefox/downloads/file/5171969/karakeep-1.2.14.xpi";
      sha256 = "8ff3fe02b286ebc446c074895621026739a80089f49c5fda3f186ae6f8aad52d";
      meta = with lib;
      {
        homepage = "https://karakeep.com";
        description = "An extension to bookmark links to karakeep.app";
        license = licenses.agpl3Only;
        mozPermissions = [
          "storage"
          "tabs"
          "contextMenus"
          "activeTab"
          "scripting"
          "https://karakeep.invalid/*"
        ];
        platforms = platforms.all;
      };
    };
    "keepa" = buildMozillaXpiAddon {
      pname = "keepa";
      version = "5.68";
      addonId = "amptra@keepa.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5166835/keepa-5.68.xpi";
      sha256 = "e03a74556f47be7a5892d798565cb9a242ae14ef6f6e12e28b1c48445c5c608b";
      meta = with lib;
      {
        homepage = "https://Keepa.com";
        description = "→ Price History charts \n→ Price Drop and Availability Alerts\n→ Over 7 billion tracked products\n→ Supports Amazon .com, .co.uk, .de, .co.jp, .fr, .ca, .it, .es, .in, .mx., .br";
        license = {
          shortName = "keepa";
          fullName = "License for Keepa.com - Amazon Price Tracker";
          url = "https://addons.mozilla.org/en-CA/firefox/addon/keepa/license/";
          free = false;
        };
        mozPermissions = [
          "storage"
          "cookies"
          "contextMenus"
          "*://*.keepa.com/*"
          "*://*.amzn.com/*"
          "*://*.amazon.com/*"
          "*://*.amazon.ca/*"
          "*://*.amazon.com.mx/*"
          "*://*.amazon.co.uk/*"
          "*://*.amazon.de/*"
          "*://*.amazon.fr/*"
          "*://*.amazon.it/*"
          "*://*.amazon.es/*"
          "*://*.amazon.co.jp/*"
          "*://*.amazon.in/*"
          "*://*.amazon.com.br/*"
          "*://*.amazon.nl/*"
          "*://*.amazon.com.au/*"
        ];
        platforms = platforms.all;
      };
    };
    "keepass-helper" = buildMozillaXpiAddon {
      pname = "keepass-helper";
      version = "1.4resigned1";
      addonId = "{e56fa932-ad2c-4cfa-b0d7-a35db1d9b0f6}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4273653/keepass_helper_url_in_title-1.4resigned1.xpi";
      sha256 = "8811193376573323610d0c1bd043c3977b6fa15fd804b37b0c4749aa9aed1fab";
      meta = with lib;
      {
        description = "Puts a hostname or a URL in the window title.\nIt does not modify the title of a tab, just the window title.\nIt does not inject any JavaScript code to a website, so it can't corrupt, nor can it be corrupted by it.";
        license = licenses.mpl20;
        mozPermissions = [ "tabs" "storage" ];
        platforms = platforms.all;
      };
    };
    "keepassxc-browser" = buildMozillaXpiAddon {
      pname = "keepassxc-browser";
      version = "1.10.5.1";
      addonId = "keepassxc-browser@keepassxc.org";
      url = "https://addons.mozilla.org/firefox/downloads/file/5444121/keepassxc_browser-1.10.5.1.xpi";
      sha256 = "a75986b38f3872d237d88f49a12495226cdeccd1afe19211676d09857809ecbb";
      meta = with lib;
      {
        homepage = "https://keepassxc.org/";
        description = "Official browser plugin for the KeePassXC password manager (https://keepassxc.org).";
        license = licenses.gpl3;
        mozPermissions = [
          "activeTab"
          "clipboardWrite"
          "contextMenus"
          "cookies"
          "nativeMessaging"
          "notifications"
          "storage"
          "tabs"
          "webNavigation"
          "webRequest"
          "webRequestBlocking"
          "https://*/*"
          "http://*/*"
          "https://api.github.com/"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "keeper-password-manager" = buildMozillaXpiAddon {
      pname = "keeper-password-manager";
      version = "18.3.1";
      addonId = "KeeperFFStoreExtension@KeeperSecurityInc";
      url = "https://addons.mozilla.org/firefox/downloads/file/5332972/keeper_password_manager-18.3.1.xpi";
      sha256 = "7a3356d14f4fa05f75badae51d784deb0d38eb46b3bfa7758f077a4a4d0958b4";
      meta = with lib;
      {
        homepage = "http://keepersecurity.com/";
        description = "Keeper is the world's most trusted password manager that secures, stores and autofills your passwords, passkeys and sensitive data across all devices with best-in-class encryption and 24/7 expert support.";
        license = {
          shortName = "keeper-password-manager";
          fullName = "End-User License Agreement for Keeper® Password Manager & Digital Vault";
          url = "https://addons.mozilla.org/en-US/firefox/addon/keeper-password-manager/eula/";
          free = false;
        };
        mozPermissions = [
          "contextMenus"
          "tabs"
          "alarms"
          "idle"
          "storage"
          "browsingData"
          "webNavigation"
          "scripting"
          "declarativeNetRequestWithHostAccess"
          "publicSuffix"
          "clipboardWrite"
          "http://*/*"
          "https://*/*"
          "webRequest"
          "webRequestBlocking"
          "<all_urls>"
          "privacy"
          "https://keepersecurity.com/vault/*"
          "https://keepersecurity.eu/vault/*"
          "https://keepersecurity.com.au/vault/*"
          "https://keepersecurity.ca/vault/*"
          "https://keepersecurity.jp/vault/*"
          "https://govcloud.keepersecurity.us/vault/*"
        ];
        platforms = platforms.all;
      };
    };
    "kiss-translator" = buildMozillaXpiAddon {
      pname = "kiss-translator";
      version = "2.2.10";
      addonId = "{fb25c100-22ce-4d5a-be7e-75f3d6f0fc13}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5431692/kiss_translator-2.2.10.xpi";
      sha256 = "32d62e227390e86872e85ada740021c7cd0709f443aae8660bc72fce2e918c16";
      meta = with lib;
      {
        homepage = "https://github.com/fishjar/kiss-translator";
        description = "Open-source bilingual translator for webpages, YouTube subtitles, PDF/EPUB, screenshots, and offline Local AI.";
        license = licenses.gpl3;
        mozPermissions = [
          "<all_urls>"
          "storage"
          "contextMenus"
          "scripting"
          "declarativeNetRequest"
          "file://*/*"
          "https://kiss-translator.rayjar.com/file-translate.html*"
          "https://fishjar.github.io/kiss-translator/file-translate.html*"
          "https://kiss-translator-dev.rayjar.com/file-translate.html*"
          "https://kiss-translator.rayjar.com/file-translate*"
          "https://fishjar.github.io/kiss-translator/file-translate*"
          "https://kiss-translator-dev.rayjar.com/file-translate*"
          "https://kiss-translator-dev.pages.dev/file-translate.html*"
          "https://kiss-translator-dev.pages.dev/file-translate*"
          "https://kiss-translator.pages.dev/file-translate.html*"
          "https://kiss-translator.pages.dev/file-translate*"
          "http://localhost/file-translate.html*"
          "http://127.0.0.1/file-translate.html*"
        ];
        platforms = platforms.all;
      };
    };
    "kristofferhagen-nord-theme" = buildMozillaXpiAddon {
      pname = "kristofferhagen-nord-theme";
      version = "2.0";
      addonId = "{e410fec2-1cbd-4098-9944-e21e708418af}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3365523/kristofferhagen_nord_theme-2.0.xpi";
      sha256 = "60b123e10d4e99deed1c4414ac784664ae5e0e0c196cd8610c468f2fa116c935";
      meta = with lib;
      {
        homepage = "https://github.com/kristofferhagen/firefox-nord-theme";
        description = "Firefox theme inspired by https://www.nordtheme.com/";
        license = licenses.cc-by-30;
        mozPermissions = [];
        platforms = platforms.all;
      };
    };
    "laboratory-by-mozilla" = buildMozillaXpiAddon {
      pname = "laboratory-by-mozilla";
      version = "3.0.8";
      addonId = "1b2383b324c8520974ee097e46301d5ca4e076de387c02886f1c6b1503671586@pokeinthe.io";
      url = "https://addons.mozilla.org/firefox/downloads/file/3716439/laboratory_by_mozilla-3.0.8.xpi";
      sha256 = "b75b09012587686df87afef671bf9f0e27a9812e94781d425032a36f38a5aba2";
      meta = with lib;
      {
        homepage = "https://github.com/april/laboratory";
        description = "Because good website security shouldn't only be available to mad scientists! Laboratory is a WebExtension that helps you generate a Content Security Policy (CSP) header for your website.";
        license = licenses.mpl20;
        mozPermissions = [
          "storage"
          "tabs"
          "webNavigation"
          "webRequest"
          "webRequestBlocking"
          "ftp://*/*"
          "http://*/*"
          "https://*/*"
          "ws://*/*"
          "wss://*/*"
        ];
        platforms = platforms.all;
      };
    };
    "languagetool" = buildMozillaXpiAddon {
      pname = "languagetool";
      version = "11.3.1";
      addonId = "languagetool-webextension@languagetool.org";
      url = "https://addons.mozilla.org/firefox/downloads/file/4958761/languagetool-11.3.1.xpi";
      sha256 = "54919c8f79989646e9ea4db5901eec7ce123170838b6db909cfd0e1e262854ae";
      meta = with lib;
      {
        homepage = "https://languagetool.org";
        description = "With this extension you can check text with the style and grammar checker LanguageTool. It finds many errors that a simple spell checker cannot detect, like mixing up there/their, a/an, or repeating a word.";
        license = {
          shortName = "languagetool";
          fullName = "Custom License for LanguageTool";
          url = "https://languagetool.org/legal/";
          free = false;
        };
        mozPermissions = [
          "activeTab"
          "storage"
          "contextMenus"
          "scripting"
          "alarms"
          "http://*/*"
          "https://*/*"
          "file:///*"
          "*://docs.google.com/document/*"
          "*://docs.google.com/presentation/*"
          "*://languagetool.org/*"
          "https://languagetool.org/*/webextension/premium-announcement*"
          "https://languagetool.org/webextension/premium-announcement*"
          "http://localhost:8000/*/webextension/premium-announcement*"
          "http://localhost:8000/webextension/premium-announcement*"
        ];
        platforms = platforms.all;
      };
    };
    "lastpass-password-manager" = buildMozillaXpiAddon {
      pname = "lastpass-password-manager";
      version = "4.159.1";
      addonId = "support@lastpass.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5413118/lastpass_password_manager-4.159.1.xpi";
      sha256 = "f09ff9bb4de6710fa7a479df5205b88eda5925230b4af516fc3eaa0f49f4da6e";
      meta = with lib;
      {
        homepage = "https://lastpass.com/";
        description = "LastPass, an award-winning password manager, saves your passwords and gives you secure access from every computer and mobile device.";
        license = {
          shortName = "unfree";
          fullName = "Unfree";
          url = "https://addons.mozilla.org/en-US/firefox/addon/lastpass-password-manager/license/";
          free = false;
        };
        mozPermissions = [
          "tabs"
          "idle"
          "notifications"
          "contextMenus"
          "scripting"
          "storage"
          "privacy"
          "webNavigation"
          "webRequest"
          "webRequestBlocking"
          "alarms"
          "cookies"
          "declarativeNetRequest"
          "http://*/*"
          "https://*/*"
          "https://lastpass.com/vault/*"
          "https://lastpass.com/migrate/*"
          "https://lastpass.com/*"
          "https://backoffice.lastpass.com/*"
          "https://signup.lastpass.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "leechblock-ng" = buildMozillaXpiAddon {
      pname = "leechblock-ng";
      version = "1.8";
      addonId = "leechblockng@proginosko.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5063822/leechblock_ng-1.8.xpi";
      sha256 = "4548328caa620ea53bfb71b01bfa59527cef5e18ad9926d7691d8600d8ac6e13";
      meta = with lib;
      {
        homepage = "https://www.proginosko.com/leechblock/";
        description = "LeechBlock NG is a simple productivity tool designed to block those time-wasting sites that can suck the life out of your working day. All you need to do is specify which sites to block and when to block them.";
        license = licenses.mpl20;
        mozPermissions = [
          "alarms"
          "menus"
          "storage"
          "tabs"
          "unlimitedStorage"
          "webNavigation"
          "<all_urls>"
          "*://*/*lb-custom*"
        ];
        platforms = platforms.all;
      };
    };
    "lemmy-keyboard-navigation" = buildMozillaXpiAddon {
      pname = "lemmy-keyboard-navigation";
      version = "2.8";
      addonId = "{d8289f13-e545-409b-a2c6-dfb0df9fa1f2}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4434045/lemmy_keyboard_navigation-2.8.xpi";
      sha256 = "5664ff33e877a9034b15425ed25ec72acd68bc459b3c0c436ed150f3767f5480";
      meta = with lib;
      {
        homepage = "https://github.com/vmavromatis/Lemmy-keyboard-navigation";
        description = "Easily navigate Lemmy with your keyboard.";
        license = licenses.gpl3;
        mozPermissions = [
          "*://*.lemmy.world/*"
          "*://*.lemmy.ml/*"
          "*://*.lemmy.ca/*"
          "*://*.lemm.ee/*"
          "*://*.feddit.de/*"
          "*://*.feddit.uk/*"
          "*://*.lemmynsfw.com/*"
          "*://*.sh.itjust.works/*"
          "*://*.beehaw.org/*"
          "*://*.midwest.social/*"
          "*://*.lemmy.one/*"
          "*://*.hexbear.net/*"
          "*://*.programming.dev/*"
          "*://*.lemmy.dbzer0.com/*"
          "*://*.discuss.tchncs.de/*"
          "*://*.lemmy.blahaj.zone/*"
          "*://*.lemmygrad.ml/*"
          "*://*.sopuli.xyz/*"
          "*://*.lemmy.sdf.org/*"
          "*://*.lemmy.zip/*"
          "*://*.aussie.zone/*"
          "*://*.feddit.nl/*"
          "*://*.infosec.pub/*"
          "*://*.reddthat.com/*"
          "*://*.slrpnk.net/*"
          "*://*.lemmy.today/*"
          "*://*.jlai.lu/*"
          "*://*.startrek.website/*"
          "*://*.pawb.social/*"
          "*://*.feddit.it/*"
          "*://*.lemmy.kya.moe/*"
          "*://*.ttrpg.network/*"
          "*://*.mander.xyz/*"
          "*://*.lemmings.world/*"
          "*://*.lemmy.eco.br/*"
          "*://*.ani.social/*"
          "*://*.lemy.lol/*"
          "*://*.lemdro.id/*"
          "*://*.lemmy.nz/*"
          "*://*.szmer.info/*"
          "*://*.discuss.online/*"
          "*://*.feddit.dk/*"
          "*://*.yiffit.net/*"
          "*://*.monero.town/*"
          "*://*.awful.systems/*"
          "*://*.feddit.nu/*"
          "*://*.thelemmy.club/*"
          "*://*.aggregatet.org/*"
          "*://*.leminal.space/*"
          "*://*.lemmy.wtf/*"
          "*://*.feddit.cl/*"
          "*://*.literature.cafe/*"
          "*://*.lemmy.cafe/*"
          "*://*.lemmy.kde.social/*"
          "*://*.rqd2.net/*"
          "*://*.lemmus.org/*"
          "*://*.mujico.org/*"
          "*://*.r.nf/*"
          "*://*.monyet.cc/*"
          "*://*.toast.ooo/*"
          "*://*.scribe.disroot.org/*"
          "*://*.dormi.zone/*"
          "*://*.hilariouschaos.com/*"
          "*://*.lemmy.myserv.one/*"
          "*://*.lemmy.whynotdrs.org/*"
          "*://*.lemmyf.uk/*"
          "*://*.linux.community/*"
          "*://*.futurology.today/*"
          "*://*.lemmy.studio/*"
          "*://*.endlesstalk.org/*"
          "*://*.possumpat.io/*"
          "*://*.lemmy.radio/*"
          "*://*.lemmy.frozeninferno.xyz/*"
          "*://*.forum.ayom.media/*"
          "*://*.lemy.nl/*"
          "*://*.yall.theatl.social/*"
          "*://*.suppo.fi/*"
          "*://*.lemmy.tf/*"
          "*://*.mtgzone.com/*"
          "*://*.feddit.ro/*"
          "*://*.sub.wetshaving.social/*"
          "*://*.foresight.wiki/*"
          "*://*.eviltoast.org/*"
          "*://*.bookwormstory.social/*"
          "*://*.lemmy.garudalinux.org/*"
          "*://*.links.hackliberty.org/*"
          "*://*.rblind.com/*"
          "*://*.retrolemmy.com/*"
          "*://*.fedit.pl/*"
          "*://*.feddit.rocks/*"
          "*://*.preserve.games/*"
          "*://*.derpzilla.net/*"
          "*://*.fanaticus.social/*"
          "*://*.real.lemmy.fan/*"
          "*://*.compuverse.uk/*"
          "*://*.tucson.social/*"
          "*://*.lazysoci.al/*"
          "*://*.communick.news/*"
          "*://*.fed.dyne.org/*"
          "*://*.lemmy.comfysnug.space/*"
          "*://*.bbs.9tail.net/*"
          "*://*.lemmy.sdfeu.org/*"
          "*://*.fasheng.ing/*"
          "*://*.lemmy.best/*"
          "*://*.linz.city/*"
          "*://*.bolha.forum/*"
          "*://*.group.lt/*"
          "*://*.community.bridgetown.pub/*"
          "*://*.blendit.bsd.cafe/*"
          "*://*.civilloquy.com/*"
          "*://*.fstab.sh/*"
          "*://*.lemmy.fornaxian.tech/*"
          "*://*.links.gayfr.online/*"
          "*://*.lemmy.ndlug.org/*"
          "*://*.booja.ca/*"
          "*://*.lemmy.zimage.com/*"
          "*://*.rollenspiel.forum/*"
          "*://*.videolovers.site/*"
          "*://*.foros.fediverso.gal/*"
          "*://*.lemmy.nexus/*"
          "*://*.lemmy.az.social/*"
          "*://*.baraza.africa/*"
          "*://*.lemmy.funami.tech/*"
          "*://*.lemmy.nauk.io/*"
          "*://*.lemmy.giftedmc.com/*"
          "*://*.tech.pr0n.pl/*"
          "*://*.lemmy.smeargle.fans/*"
          "*://*.lemmy.browntown.dev/*"
          "*://*.lm.korako.me/*"
          "*://*.lemmy.dynatron.me/*"
          "*://*.lemmy.spacestation14.com/*"
          "*://*.lemmy.calvss.com/*"
          "*://*.kutsuya.dev/*"
          "*://*.champserver.net/*"
          "*://*.lu.skbo.net/*"
          "*://*.lemmy.beru.co/*"
          "*://*.lemmyis.fun/*"
          "*://*.community.ivedonestranger.xyz/*"
          "*://*.hackertalks.com/*"
          "*://*.sffa.community/*"
          "*://*.lemmy.tellyou.social/*"
          "*://*.lemmy.unryzer.eu/*"
          "*://*.lemmy.brief.guru/*"
          "*://*.linkage.ds8.zone/*"
          "*://*.lemmy.artivain.com/*"
          "*://*.orcas.enjoying.yachts/*"
          "*://*.lemmy.billiam.net/*"
          "*://*.lemmy.asc6.org/*"
          "*://*.lebowski.social/*"
          "*://*.lemmy.max-p.me/*"
          "*://*.zerobytes.monster/*"
          "*://*.bitforged.space/*"
          "*://*.lemmy.thenewgaming.de/*"
          "*://*.campfyre.nickwebster.dev/*"
          "*://*.nodesphere.site/*"
          "*://*.nom.mom/*"
          "*://*.no.lastname.nz/*"
          "*://*.lemmy.institute/*"
          "*://*.lemmy.uhhoh.com/*"
          "*://*.r-sauna.fi/*"
          "*://*.lemmy.ohaa.xyz/*"
          "*://*.mycelial.nexus/*"
          "*://*.0xdd.org.ru/*"
          "*://*.1337lemmy.com/*"
          "*://*.lemmy.mbl.social/*"
          "*://*.lonestarlemmy.mooo.com/*"
          "*://*.lt.harding.dev/*"
          "*://*.lemmy.pussthecat.org/*"
          "*://*.lem.monster/*"
          "*://*.l.deltaa.xyz/*"
          "*://*.lemmy.starbase80.dev/*"
          "*://*.lemmy.beagle.quest/*"
          "*://*.corndog.social/*"
          "*://*.vger.social/*"
          "*://*.nexxis.social/*"
          "*://*.lemmy.staphup.nl/*"
          "*://*.lemmy.deedium.nl/*"
          "*://*.lemmy.mindoki.com/*"
          "*://*.lemmy.chiisana.net/*"
          "*://*.lemmy.monster/*"
          "*://*.lemmy.sirmaple.ca/*"
          "*://*.lemmy.jamesj999.co.uk/*"
          "*://*.moose.best/*"
          "*://*.sedd.it/*"
          "*://*.social.dn42.us/*"
          "*://*.lemmy.gwa.app/*"
          "*://*.fanexus.com/*"
          "*://*.femboys.bar/*"
          "*://*.l.os33.co/*"
          "*://*.deathscroll.p3nguin.org/*"
          "*://*.lemmy.noellesporn.de/*"
          "*://*.lemmy.shtuf.eu/*"
          "*://*.lemmy.toldi.eu/*"
          "*://*.lemmy.keychat.org/*"
          "*://*.lemmy.urbanhost.top/*"
          "*://*.usenet.lol/*"
          "*://*.lemmy.trippy.pizza/*"
          "*://*.lemmy.bosio.info/*"
          "*://*.lemmy.schlunker.com/*"
          "*://*.lemmy.unboiled.info/*"
          "*://*.lem.cochrun.xyz/*"
          "*://*.lemmy.federate.cc/*"
          "*://*.lemmy.mlaga97.space/*"
          "*://*.lemmy.bulwarkob.com/*"
          "*://*.lemmy.elashri.eu.org/*"
          "*://*.0d.gs/*"
          "*://*.lemmy.timothyhay.org/*"
          "*://*.lemmy.ubergeek77.chat/*"
          "*://*.lemmy.physfluids.fr/*"
          "*://*.lm.byteme.social/*"
          "*://*.lemmy.dexlit.xyz/*"
          "*://*.corrigan.space/*"
          "*://*.exng.meme/*"
          "*://*.lem.nimmog.uk/*"
          "*://*.lemmy.moocloud.party/*"
          "*://*.europa.cyberveins.eu/*"
          "*://*.lemmings.sopelj.ca/*"
          "*://*.fedimav.win/*"
          "*://*.lemmy.jacaranda.club/*"
          "*://*.lemmy.co.nz/*"
          "*://*.discuss.jacen.moe/*"
          "*://*.lemmy.conorab.com/*"
          "*://*.lemmy.100010101.xyz/*"
          "*://*.lemmy.potatoe.ca/*"
          "*://*.lemmy.vegan.dev/*"
          "*://*.lemmy.aisteru.ch/*"
          "*://*.lemmy.atheos.org/*"
          "*://*.lemmy.multivers.cc/*"
          "*://*.lem.free.as/*"
          "*://*.lemmy.cheesesnakes.net/*"
          "*://*.lemmy.emerald.show/*"
          "*://*.links.rocks/*"
          "*://*.lemmy.jnks.xyz/*"
          "*://*.social.rocketsfall.net/*"
          "*://*.tacobu.de/*"
          "*://*.lemmy.fedifriends.social/*"
          "*://*.lemmy.federate.lol/*"
          "*://*.acqrs.co.uk/*"
          "*://*.lemmy.ssba.com/*"
          "*://*.social.nerdhouse.io/*"
          "*://*.libretechni.ca/*"
          "*://*.lemmy.moorenet.casa/*"
          "*://*.lemuria.es/*"
          "*://*.lemmy.lacaveatonton.ovh/*"
          "*://*.lemmy.ananace.dev/*"
          "*://*.odin.lanofthedead.xyz/*"
          "*://*.lemmy.capebreton.social/*"
          "*://*.proit.org/*"
          "*://*.lemmy.electrospek.com/*"
          "*://*.feditown.com/*"
          "*://*.lemmy.balamb.fr/*"
          "*://*.lemmy.federated.club/*"
          "*://*.lemmy.fwgx.uk/*"
          "*://*.lemmy.schoenwolf-schroeder.com/*"
          "*://*.lemmy.stuart.fun/*"
          "*://*.lemmy.killtime.online/*"
          "*://*.radiation.party/*"
          "*://*.lemmy.muffalings.com/*"
          "*://*.lemmy.mrm.one/*"
          "*://*.lemmy.fromshado.ws/*"
          "*://*.lemmy.criticalbasics.xyz/*"
          "*://*.lemmy.sietch.online/*"
          "*://*.lemmy.jigoku.us.to/*"
          "*://*.lemmy.blackeco.com/*"
          "*://*.unreachable.cloud/*"
          "*://*.fjdk.uk/*"
          "*://*.lemmy.simpl.website/*"
          "*://*.lemmy.z0r.co/*"
          "*://*.lemmy.kfed.org/*"
          "*://*.lemmy.505dude.com/*"
          "*://*.lemmy.unknownsys.com/*"
          "*://*.lemmy.pierre-couy.fr/*"
          "*://*.lemmy.installation00.org/*"
          "*://*.lemmy.scam-mail.me/*"
          "*://*.lmy.brx.io/*"
          "*://*.social.ggbox.fr/*"
          "*://*.lemmy.servarr.com/*"
          "*://*.falconry.party/*"
          "*://*.lemmy.8th.world/*"
          "*://*.actuallyruben.nl/*"
          "*://*.lemmy.procrastinati.org/*"
          "*://*.lemmy.michaelsasser.org/*"
          "*://*.lemmy.menos.gotdns.org/*"
          "*://*.lemmy.pe1uca.dev/*"
          "*://*.lemmy.mebitek.com/*"
          "*://*.l.sw0.com/*"
          "*://*.lemmy.sumuun.net/*"
          "*://*.lemmy.nekusoul.de/*"
          "*://*.lemmy.telaax.com/*"
          "*://*.federation.red/*"
          "*://*.jemmy.jeena.net/*"
          "*://*.lemmy.inbutts.lol/*"
          "*://*.catata.fish/*"
          "*://*.lx.pontual.social/*"
          "*://*.s.jape.work/*"
          "*://*.lemmy.remotelab.uk/*"
          "*://*.lmy.sagf.io/*"
          "*://*.reddrefuge.com/*"
          "*://*.lemmy.mkwarman.com/*"
          "*://*.lemmy.timwaterhouse.com/*"
          "*://*.lemmy.laustinspace.dev/*"
          "*://*.kulupu.duckdns.org/*"
          "*://*.l.henlo.fi/*"
          "*://*.lem.a3a2.uk/*"
          "*://*.lemmy.byrdcrouse.com/*"
          "*://*.lemmy.works/*"
          "*://*.lemmy.temporus.me/*"
          "*://*.spgrn.com/*"
          "*://*.lemmy.parastor.net/*"
          "*://*.le.fduck.net/*"
          "*://*.lemmy.stefanoprenna.com/*"
          "*://*.lm.madiator.cloud/*"
          "*://*.lemmy.fish/*"
          "*://*.lemmy.magnor.ovh/*"
          "*://*.lemmy.davidfreina.at/*"
          "*://*.lemmy.zxcvn.xyz/*"
          "*://*.ukfli.uk/*"
          "*://*.l.mchome.net/*"
          "*://*.lemmy.duck.cafe/*"
          "*://*.lemmy.cultimean.group/*"
          "*://*.lemmy.secnd.me/*"
          "*://*.lemmy.yachts/*"
          "*://*.lemmy.jaypg.pw/*"
          "*://*.lemmy.sebbem.se/*"
          "*://*.lemmy.amxl.com/*"
          "*://*.lemmy.umucat.day/*"
          "*://*.halubilo.social/*"
          "*://*.lemmy.mats.ooo/*"
          "*://*.kyu.de/*"
          "*://*.lemmy.janiak.cc/*"
          "*://*.swg-empire.de/*"
          "*://*.tkohhh.social/*"
          "*://*.covert.nexus/*"
          "*://*.lemmy.mengsk.org/*"
          "*://*.lemmy.menf.in/*"
          "*://*.lemmy.jmtr.org/*"
          "*://*.lemmy.778419.xyz/*"
          "*://*.social2.williamyam.com/*"
          "*://*.lemmy.darvit.nl/*"
          "*://*.news.idlestate.org/*"
          "*://*.t.bobamilktea.xyz/*"
          "*://*.eventfrontier.com/*"
          "*://*.lm.williampuckering.com/*"
          "*://*.lemmy.tomaz.me/*"
          "*://*.lemmy.t-rg.ws/*"
          "*://*.lemmy.javant.xyz/*"
          "*://*.drlemmy.net/*"
          "*://*.lemmy.helios42.de/*"
          "*://*.1.federated.test.lem.rocks/*"
          "*://*.lemmy.foxden.party/*"
          "*://*.lemmy.hqueue.dev/*"
          "*://*.lemmy.nicknakin.com/*"
          "*://*.mimiclem.me/*"
          "*://*.lemmy-api.ten4ward.social/*"
          "*://*.casavaga.com/*"
          "*://*.lemmy.blugatch.tube/*"
          "*://*.lemmy.eatsleepcode.ca/*"
          "*://*.lmmy.dk/*"
          "*://*.lemmy.nerdcore.social/*"
          "*://*.lemmy.anonion.social/*"
          "*://*.lemmy.mods4ever.com/*"
          "*://*.social.packetloss.gg/*"
          "*://*.lm.inu.is/*"
          "*://*.lemmy.bmck.au/*"
          "*://*.lemmy.demonoftheday.eu/*"
          "*://*.lemmy.myspamtrap.com/*"
          "*://*.lemmy.imagisphe.re/*"
          "*://*.lemmy.dudeami.win/*"
          "*://*.community.adiquaints.moe/*"
          "*://*.lem.serkozh.me/*"
          "*://*.lemmy.saik0.com/*"
          "*://*.reddeet.com/*"
          "*://*.lemmy.despotes.nl/*"
          "*://*.lemmy.redkrieg.com/*"
          "*://*.lemmy.marud.fr/*"
          "*://*.mlem.eldritch.gift/*"
          "*://*.rentadrunk.org/*"
          "*://*.rekabu.ru/*"
          "*://*.notdigg.com/*"
          "*://*.fed.rosssi.co.uk/*"
          "*://*.bin.pztrn.name/*"
          "*://*.krabb.org/*"
          "*://*.lemmy.bitgoblin.tech/*"
          "*://*.lemmy.skyjake.fi/*"
          "*://*.wired.bluemarch.art/*"
          "*://*.psychedelia.ink/*"
          "*://*.fedii.me/*"
          "*://*.doomscroll.n8e.dev/*"
          "*://*.lemmy.team/*"
          "*://*.lemmy.johnnei.org/*"
          "*://*.lemmy.xoynq.com/*"
          "*://*.lemmy.projetretro.io/*"
          "*://*.lemmy.sysctl.io/*"
          "*://*.lemmy.fosshost.com/*"
          "*://*.links.roobre.es/*"
          "*://*.lemmys.hivemind.at/*"
          "*://*.lemmy.okr765.com/*"
          "*://*.lemmy.skoops.social/*"
          "*://*.qlemmy.com/*"
          "*://*.lemmy.teuto.icu/*"
          "*://*.lemmy.pixelcollider.net/*"
          "*://*.orbiting.observer/*"
          "*://*.lemmy.deadca.de/*"
          "*://*.lemmy.tr00st.co.uk/*"
          "*://*.lemmy.razbot.xyz/*"
          "*://*.lef.li/*"
          "*://*.lemmy.masto.community/*"
          "*://*.lemmy.86thumbs.net/*"
          "*://*.lemmy.schuerz.at/*"
          "*://*.badatbeing.social/*"
          "*://*.upvote.au/*"
          "*://*.nba.space/*"
          "*://*.lemmy.bleh.au/*"
          "*://*.lemmy.ahall.se/*"
          "*://*.hyperfair.link/*"
          "*://*.ezekielrage.com/*"
          "*://*.gioia.news/*"
          "*://*.soc.ebmn.io/*"
          "*://*.ythreektech.com/*"
          "*://*.lemmy.lukeog.com/*"
          "*://*.lemmyland.com/*"
          "*://*.lemmy.shiny-task.com/*"
          "*://*.lemmy.cronyakatsuki.xyz/*"
          "*://*.lemmy.emphisia.nl/*"
          "*://*.lemmy.cloudhub.social/*"
          "*://*.dendarii.alaeron.com/*"
          "*://*.borg.chat/*"
          "*://*.lemmy.linden.social/*"
          "*://*.lemmy.mbirth.uk/*"
          "*://*.lemmy.srcfiles.zip/*"
          "*://*.lemmy.hybridsarcasm.xyz/*"
          "*://*.lemmy.antisocial.ly/*"
          "*://*.lemmy.self-hosted.site/*"
          "*://*.lemmy.socdojo.com/*"
          "*://*.lemmy.horwood.cloud/*"
          "*://*.lemmy.megumin.org/*"
          "*://*.biglemmowski.win/*"
          "*://*.bodega.radioaconchego.org/*"
          "*://*.lemmy.onlylans.io/*"
          "*://*.lemmy2.emerald.show/*"
          "*://*.l.roofo.cc/*"
          "*://*.lemmy.dropdoos.nl/*"
          "*://*.lemmy.pwarde.nl/*"
          "*://*.popplesburger.hilciferous.nl/*"
          "*://*.sha1.nl/*"
          "*://*.lemmy.bismith.net/*"
          "*://*.lemmy.doomeer.com/*"
          "*://*.omg.qa/*"
          "*://*.disflux.org/*"
          "*://*.lemmy.baie.me/*"
          "*://*.lemmy.datatekniker.dev/*"
          "*://*.social.coalition.space/*"
          "*://*.lemmy.vyizis.tech/*"
          "*://*.lemmy.mariusdavid.fr/*"
          "*://*.lemmy.darmstadt.social/*"
          "*://*.lem.ur-mom.gay/*"
          "*://*.lemmy.uninsane.org/*"
          "*://*.lemmy.minigubben.se/*"
          "*://*.lemmy.nine-hells.net/*"
          "*://*.lemmy.website/*"
          "*://*.lemmy.help/*"
          "*://*.lemmy.vinodjam.com/*"
          "*://*.derp.foo/*"
          "*://*.azgil.net/*"
          "*://*.lemmy.onitato.com/*"
          "*://*.lemmy.safe-internet.org/*"
          "*://*.lm.boing.icu/*"
          "*://*.lemmy.absolutesix.com/*"
          "*://*.lemmy.meissners.me/*"
          "*://*.gock.shop/*"
          "*://*.lemmy.kutara.io/*"
          "*://*.lemmy.kms.onl/*"
          "*://*.lemmy.estrogen.plus/*"
          "*://*.l.7rg1nt.moe/*"
          "*://*.beta.programming.dev/*"
          "*://*.lemmy.run/*"
          "*://*.lemmy.bit-refined.eu/*"
          "*://*.social.sour.is/*"
          "*://*.lemmy.minecloud.ro/*"
          "*://*.leuker.me/*"
          "*://*.lemmy.tobyvin.dev/*"
          "*://*.lemmy.zenithia.net/*"
          "*://*.diagonlemmy.social/*"
          "*://*.lemmy.thesanewriter.com/*"
          "*://*.3t.au/*"
          "*://*.arpa.dev/*"
          "*://*.kbin.tancomps.net/*"
          "*://*.lemmy.catasaur.xyz/*"
          "*://*.theculture.social/*"
          "*://*.lemmy.w9r.de/*"
          "*://*.lemmy.0upti.me/*"
          "*://*.l.60228.dev/*"
          "*://*.switter.su/*"
          "*://*.social.poisson.me/*"
          "*://*.lemmy.snekerpimp.space/*"
          "*://*.kbin.thicknahalf.com/*"
          "*://*.lemmy.hstx.eu/*"
          "*://*.tldr.ar/*"
          "*://*.lemmy.piperservers.net/*"
          "*://*.nc.gnzl.cl/*"
          "*://*.lm.sethp.cc/*"
          "*://*.lemmy.dayl.in/*"
          "*://*.le-me.xyz/*"
          "*://*.lm.possum.city/*"
          "*://*.lemmy.syrasu.com/*"
          "*://*.reseed.it/*"
          "*://*.l3mmy.com/*"
          "*://*.distress.digital/*"
          "*://*.fuck.markets/*"
          "*://*.whemic.xyz/*"
          "*://*.lemmy.moonling.nl/*"
          "*://*.lemmy.graphics/*"
          "*://*.lemmy.tario.org/*"
          "*://*.hoihoi.superboi.eu.org/*"
          "*://*.r.irithyll.cc/*"
          "*://*.some.institute/*"
          "*://*.lemmy.sarcasticdeveloper.com/*"
          "*://*.bilin.xyz/*"
          "*://*.lemmy-boop-u16078.vm.elestio.app/*"
          "*://*.lemmy.nannoda.com/*"
          "*://*.l.dongxi.ca/*"
          "*://*.lemmy.azamserver.com/*"
          "*://*.l.u0c.cc/*"
          "*://*.lemmy.coffee-beanz.com/*"
          "*://*.forum.penclub.club/*"
          "*://*.martinlm.now-dns.net/*"
          "*://*.lemmy.uno/*"
          "*://*.lemmy.grupotd.nat.cu/*"
          "*://*.selfhosted.forum/*"
          "*://*.soccer.forum/*"
          "*://*.lemmy.lantian.pub/*"
          "*://*.hardware.watch/*"
          "*://*.viewfinder.pro/*"
          "*://*.metapowers.org/*"
          "*://*.sfw.community/*"
          "*://*.lemmy.nikore.net/*"
          "*://*.nfl.community/*"
          "*://*.lemmy.daponline.com/*"
          "*://*.fenmou.cyou/*"
          "*://*.metacritics.zone/*"
          "*://*.academy.garden/*"
          "*://*.indiehackers.space/*"
          "*://*.cafe.rafled.com/*"
          "*://*.lemmy.helvetet.eu/*"
          "*://*.lemmy.datura.network/*"
          "*://*.community.genky.duckdns.org/*"
          "*://*.lmy.carbons.cc/*"
          "*://*.donky.social/*"
          "*://*.level-up.zone/*"
          "*://*.lemmy.meatballwizard.com/*"
          "*://*.style.land/*"
          "*://*.lemmy.hunterjozwiak.com/*"
          "*://*.lemmy.simonbu.se/*"
          "*://*.lemmy.coupou.fr/*"
          "*://*.lemmy.artichokenetwork.com/*"
          "*://*.news.wigger.one/*"
          "*://*.lemmy.dogboy.xyz/*"
          "*://*.lemmy.272254864.xyz/*"
          "*://*.lemmy.ch3n2k.com/*"
          "*://*.foss.ly/*"
          "*://*.stammtisch.hallertau.social/*"
          "*://*.netheads.online/*"
          "*://*.lemmy.services.coupou.fr/*"
          "*://*.gearhead.town/*"
          "*://*.expats.zone/*"
          "*://*.hi-fi.community/*"
          "*://*.lem.ph3j.com/*"
          "*://*.dev.lemmy.world/*"
          "*://*.poweruser.forum/*"
          "*://*.healthy.community/*"
          "*://*.blockchained.world/*"
          "*://*.lemmy.init2null.com/*"
          "*://*.le.weme.wtf/*"
        ];
        platforms = platforms.all;
      };
    };
    "less-mixes-for-youtube" = buildMozillaXpiAddon {
      pname = "less-mixes-for-youtube";
      version = "3.1.4";
      addonId = "yt-less-mixes@example.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5147395/less_mixes_for_youtube-3.1.4.xpi";
      sha256 = "9c04cd53c8cdc0d7722ff1b311edf3779f9c231fafdaf28b34d97c1076be7810";
      meta = with lib;
      {
        description = "Prevent YouTube Mix generation for music videos";
        license = licenses.mpl20;
        mozPermissions = [
          "declarativeNetRequestWithHostAccess"
          "storage"
          "*://*.youtube.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "lesspass" = buildMozillaXpiAddon {
      pname = "lesspass";
      version = "11.0.10";
      addonId = "contact@lesspass.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/4469049/lesspass-11.0.10.xpi";
      sha256 = "2bc5fef7c74f770b2b2394fcbc7cd758a219f158784aaffff63c1942f96f38e8";
      meta = with lib;
      {
        homepage = "https://github.com/lesspass/lesspass";
        description = "Use LessPass add-on to generate complex passwords and log in  automatically to all your sites";
        license = licenses.gpl3;
        mozPermissions = [ "activeTab" ];
        platforms = platforms.all;
      };
    };
    "lexicon" = buildMozillaXpiAddon {
      pname = "lexicon";
      version = "1.7.0";
      addonId = "{b2f51f6b-a485-43dd-bebd-eb1ea3e9d9d2}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4457540/lexicon-1.7.0.xpi";
      sha256 = "57cffe22da553de6d1661d3eba60624d7736a3510fc1ea5247961583ba62463d";
      meta = with lib;
      {
        homepage = "https://github.com/akvedi/lexicon";
        description = "Quickly Define Words While You Browse By Just Double Clicking On The Word, Create and Organize Your Own Word Bank With Personal Dictionary";
        license = licenses.gpl3;
        mozPermissions = [
          "storage"
          "https://www.google.com/"
          "https://www.bing.com/"
          "contextMenus"
          "activeTab"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "libkey-nomad" = buildMozillaXpiAddon {
      pname = "libkey-nomad";
      version = "1.61.2";
      addonId = "{f282d54d-83cc-45f5-b3e5-65888de1682b}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5214822/libkey_nomad-1.61.2.xpi";
      sha256 = "f6f165201572522b60c9a94454c54b5fdd2a8dfb6ee366b4184014edc18b0db1";
      meta = with lib;
      {
        homepage = "https://thirdiron.com/libkey-nomad/";
        description = "One-click access to millions of scholarly articles.";
        license = {
          shortName = "allrightsreserved";
          fullName = "All Rights Reserved";
          url = "https://en.wikipedia.org/w/index.php?title=All_rights_reserved&oldid=1101263186";
          free = false;
        };
        mozPermissions = [
          "storage"
          "alarms"
          "contextMenus"
          "menus"
          "http://*/*"
          "https://*/*"
          "file://*/*"
        ];
        platforms = platforms.all;
      };
    };
    "libredirect" = buildMozillaXpiAddon {
      pname = "libredirect";
      version = "3.5.1";
      addonId = "7esoorv3@alefvanoon.anonaddy.me";
      url = "https://addons.mozilla.org/firefox/downloads/file/5207393/libredirect-3.5.1.xpi";
      sha256 = "cd0796cbcaf9f7eb2643e9b937dc735526605e6eae925eda2a28b2e703bff234";
      meta = with lib;
      {
        homepage = "https://libredirect.manerakai.com/";
        description = "Redirects YouTube, Twitter, TikTok... requests to alternative privacy friendly frontends.";
        license = licenses.gpl3;
        mozPermissions = [
          "webRequest"
          "webRequestBlocking"
          "storage"
          "clipboardWrite"
          "contextMenus"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "lichess-tools-by-siderite" = buildMozillaXpiAddon {
      pname = "lichess-tools-by-siderite";
      version = "2.5.20";
      addonId = "{052ad9f9-a99a-483b-bd8b-67e1a7065548}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5425478/lichess_tools_by_siderite-2.5.20.xpi";
      sha256 = "ec93ae5c79046da5a2ade4f2239a2a69f38d8b0b47930c50000442cf2a64514b";
      meta = with lib;
      {
        homepage = "https://siderite.dev/LiChessTools/";
        description = "Turbocharge lichess.org with a ton of features";
        license = licenses.mit;
        mozPermissions = [
          "activeTab"
          "https://lichess.org/*"
          "https://lichess.dev/*"
          "https://testy.lichess.dev/*"
          "https://*.lichessladders.com/*"
          "https://api.chess-insights.app/*"
          "https://api.knightmareschess.com/*"
          "*://lichess.org/*"
          "*://lichess.dev/*"
          "*://testy.lichess.dev/*"
        ];
        platforms = platforms.all;
      };
    };
    "limit-limit-distracting-sites" = buildMozillaXpiAddon {
      pname = "limit-limit-distracting-sites";
      version = "0.1.4";
      addonId = "{26ebede3-10ce-443c-bb0e-7f490cad0ec8}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3531148/limit_limit_distracting_sites-0.1.4.xpi";
      sha256 = "2e56919cab89815e80e4f0119d950e542697eb0b8dc1d63bfb9e34ccc80ad0bf";
      meta = with lib;
      {
        homepage = "https://freedom.to";
        description = "Limit your time spent on distracting sites. Limit is an extension that allows you to set time limits for distracting websites.";
        license = {
          shortName = "unfree";
          fullName = "Unfree";
          url = "https://freedom.to/terms";
          free = false;
        };
        mozPermissions = [
          "tabs"
          "activeTab"
          "storage"
          "idle"
          "notifications"
          "*://*/*"
        ];
        platforms = platforms.all;
      };
    };
    "limit-tabs" = buildMozillaXpiAddon {
      pname = "limit-tabs";
      version = "2.2.10";
      addonId = "rudolf.fernandes@gmail.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/4490148/rudolf_fernandes-2.2.10.xpi";
      sha256 = "cc343211154fde95c91d2f41e7b5a7d4489717c30e4a6cc816b4fcf2b65f6408";
      meta = with lib;
      {
        description = "Limits tabs to maintain system responsiveness.";
        license = licenses.gpl3;
        mozPermissions = [ "storage" ];
        platforms = platforms.all;
      };
    };
    "lingq-importer2" = buildMozillaXpiAddon {
      pname = "lingq-importer2";
      version = "3.0.0";
      addonId = "{e84c7711-c738-409a-879d-3f20cb087563}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5336999/lingq_importer2-3.0.0.xpi";
      sha256 = "32496bd549f1534d898f0bf2e71baceb8a7b499b7044587da0f4c4118243a317";
      meta = with lib;
      {
        homepage = "https://www.lingq.com/";
        description = "Automatically import foreign language pages, videos, movies from the web &amp; study them with LingQ's web &amp; mobile language learning apps.";
        license = licenses.gpl3;
        mozPermissions = [
          "activeTab"
          "cookies"
          "storage"
          "scripting"
          "https://*.netflix.com/*"
          "https://*.primevideo.com/*"
          "https://*.amazon.de/gp/video/*"
          "https://*.amazon.de/-/*/gp/video/*"
          "https://*.amazon.co.jp/gp/video/*"
          "https://*.amazon.co.jp/-/*/gp/video/*"
          "https://*.amazon.it/gp/video/*"
          "https://*.amazon.it/-/*/gp/video/*"
          "https://*.amazon.fr/gp/video/*"
          "https://*.amazon.fr/-/*/gp/video/*"
          "https://*.amazon.es/gp/video/*"
          "https://*.amazon.es/-/*/gp/video/*"
          "https://*.amazon.nl/gp/video/*"
          "https://*.amazon.nl/-/*/gp/video/*"
          "https://*.amazon.pl/gp/video/*"
          "https://*.amazon.pl/-/*/gp/video/*"
          "https://*.amazon.se/gp/video/*"
          "https://*.amazon.se/-/*/gp/video/*"
          "https://*.amazon.com.tr/gp/video/*"
          "https://*.amazon.com.tr/-/*/gp/video/*"
          "https://*.youtube.com/*"
          "https://tv.apple.com/*"
          "https://*.lingq.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "link-cleaner" = buildMozillaXpiAddon {
      pname = "link-cleaner";
      version = "1.6resigned1";
      addonId = "{6d85dea2-0fb4-4de3-9f8c-264bce9a2296}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4272011/link_cleaner-1.6resigned1.xpi";
      sha256 = "16dbaf948c31ed586e64301d5809d7b11dd07014bf5edb5f7b1b4bfa30d40ff0";
      meta = with lib;
      {
        homepage = "https://github.com/idlewan/link_cleaner";
        description = "Clean URLs that are about to be visited:\n- removes utm_* parameters\n- on item pages of aliexpress and amazon, removes tracking parameters\n- skip redirect pages of facebook, steam and reddit";
        license = licenses.gpl3;
        mozPermissions = [ "<all_urls>" "webRequest" "webRequestBlocking" ];
        platforms = platforms.all;
      };
    };
    "link-gopher" = buildMozillaXpiAddon {
      pname = "link-gopher";
      version = "2.7.1";
      addonId = "linkgopher@oooninja.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5052945/link_gopher-2.7.1.xpi";
      sha256 = "ff395fc702eaebf465ef21f9e95e1092f6454ac5b7e42fab04daa7d5f288b060";
      meta = with lib;
      {
        homepage = "http://sites.google.com/site/linkgopher/";
        description = "Extracts all links from web page, sorts them, removes duplicates, and displays them in a new tab for inspection or copy and paste into other systems.";
        license = licenses.gpl3;
        mozPermissions = [ "scripting" ];
        platforms = platforms.all;
      };
    };
    "linkding-extension" = buildMozillaXpiAddon {
      pname = "linkding-extension";
      version = "1.15.1";
      addonId = "{61a05c39-ad45-4086-946f-32adb0a40a9d}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4860177/linkding_extension-1.15.1.xpi";
      sha256 = "e32bfc2e21c8d4035212fac3cc2eadcd78fe7016352353df0d3400342953671d";
      meta = with lib;
      {
        homepage = "https://github.com/sissbruecker/linkding-extension/";
        description = "Companion extension for the linkding bookmark manager";
        license = licenses.mit;
        mozPermissions = [
          "tabs"
          "storage"
          "contextMenus"
          "http://*/*"
          "https://*/*"
        ];
        platforms = platforms.all;
      };
    };
    "linkding-injector" = buildMozillaXpiAddon {
      pname = "linkding-injector";
      version = "1.3.11";
      addonId = "{19561335-5a63-4b4e-8182-1eced17f9b47}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4993935/linkding_injector-1.3.11.xpi";
      sha256 = "1c34355c9f55689c7d97bbb3394311c68fc1422b6584db267108457dab94dcef";
      meta = with lib;
      {
        homepage = "https://github.com/Fivefold/linkding-injector";
        description = "Injects search results from the linkding bookmark service into search pages like google and duckduckgo";
        license = licenses.mit;
        mozPermissions = [
          "storage"
          "*://duckduckgo.com/*"
          "*://*.duckduckgo.com/*"
          "*://search.brave.com/*"
          "*://kagi.com/*"
          "*://www.qwant.com/*"
          "*://*/search?*"
          "*://*/search"
          "*://*.google.com/*"
          "*://*.google.ad/*"
          "*://*.google.ae/*"
          "*://*.google.com.af/*"
          "*://*.google.com.ag/*"
          "*://*.google.com.ai/*"
          "*://*.google.al/*"
          "*://*.google.am/*"
          "*://*.google.co.ao/*"
          "*://*.google.com.ar/*"
          "*://*.google.as/*"
          "*://*.google.at/*"
          "*://*.google.com.au/*"
          "*://*.google.az/*"
          "*://*.google.ba/*"
          "*://*.google.com.bd/*"
          "*://*.google.be/*"
          "*://*.google.bf/*"
          "*://*.google.bg/*"
          "*://*.google.com.bh/*"
          "*://*.google.bi/*"
          "*://*.google.bj/*"
          "*://*.google.com.bn/*"
          "*://*.google.com.bo/*"
          "*://*.google.com.br/*"
          "*://*.google.bs/*"
          "*://*.google.bt/*"
          "*://*.google.co.bw/*"
          "*://*.google.by/*"
          "*://*.google.com.bz/*"
          "*://*.google.ca/*"
          "*://*.google.cd/*"
          "*://*.google.cf/*"
          "*://*.google.cg/*"
          "*://*.google.ch/*"
          "*://*.google.ci/*"
          "*://*.google.co.ck/*"
          "*://*.google.cl/*"
          "*://*.google.cm/*"
          "*://*.google.cn/*"
          "*://*.google.com.co/*"
          "*://*.google.co.cr/*"
          "*://*.google.com.cu/*"
          "*://*.google.cv/*"
          "*://*.google.com.cy/*"
          "*://*.google.cz/*"
          "*://*.google.de/*"
          "*://*.google.dj/*"
          "*://*.google.dk/*"
          "*://*.google.dm/*"
          "*://*.google.com.do/*"
          "*://*.google.dz/*"
          "*://*.google.com.ec/*"
          "*://*.google.ee/*"
          "*://*.google.com.eg/*"
          "*://*.google.es/*"
          "*://*.google.com.et/*"
          "*://*.google.fi/*"
          "*://*.google.com.fj/*"
          "*://*.google.fm/*"
          "*://*.google.fr/*"
          "*://*.google.ga/*"
          "*://*.google.ge/*"
          "*://*.google.gg/*"
          "*://*.google.com.gh/*"
          "*://*.google.com.gi/*"
          "*://*.google.gl/*"
          "*://*.google.gm/*"
          "*://*.google.gr/*"
          "*://*.google.com.gt/*"
          "*://*.google.gy/*"
          "*://*.google.com.hk/*"
          "*://*.google.hn/*"
          "*://*.google.hr/*"
          "*://*.google.ht/*"
          "*://*.google.hu/*"
          "*://*.google.co.id/*"
          "*://*.google.ie/*"
          "*://*.google.co.il/*"
          "*://*.google.im/*"
          "*://*.google.coIn/*"
          "*://*.google.iq/*"
          "*://*.google.is/*"
          "*://*.google.it/*"
          "*://*.google.je/*"
          "*://*.google.com.jm/*"
          "*://*.google.jo/*"
          "*://*.google.co.jp/*"
          "*://*.google.co.ke/*"
          "*://*.google.com.kh/*"
          "*://*.google.ki/*"
          "*://*.google.kg/*"
          "*://*.google.co.kr/*"
          "*://*.google.com.kw/*"
          "*://*.google.kz/*"
          "*://*.google.la/*"
          "*://*.google.com.lb/*"
          "*://*.google.li/*"
          "*://*.google.lk/*"
          "*://*.google.co.ls/*"
          "*://*.google.lt/*"
          "*://*.google.lu/*"
          "*://*.google.lv/*"
          "*://*.google.com.ly/*"
          "*://*.google.co.ma/*"
          "*://*.google.md/*"
          "*://*.google.me/*"
          "*://*.google.mg/*"
          "*://*.google.mk/*"
          "*://*.google.ml/*"
          "*://*.google.com.mm/*"
          "*://*.google.mn/*"
          "*://*.google.ms/*"
          "*://*.google.com.mt/*"
          "*://*.google.mu/*"
          "*://*.google.mv/*"
          "*://*.google.mw/*"
          "*://*.google.com.mx/*"
          "*://*.google.com.my/*"
          "*://*.google.co.mz/*"
          "*://*.google.com.na/*"
          "*://*.google.com.ng/*"
          "*://*.google.com.ni/*"
          "*://*.google.ne/*"
          "*://*.google.nl/*"
          "*://*.google.no/*"
          "*://*.google.com.np/*"
          "*://*.google.nr/*"
          "*://*.google.nu/*"
          "*://*.google.co.nz/*"
          "*://*.google.com.om/*"
          "*://*.google.com.pa/*"
          "*://*.google.com.pe/*"
          "*://*.google.com.pg/*"
          "*://*.google.com.ph/*"
          "*://*.google.com.pk/*"
          "*://*.google.pl/*"
          "*://*.google.pn/*"
          "*://*.google.com.pr/*"
          "*://*.google.ps/*"
          "*://*.google.pt/*"
          "*://*.google.com.py/*"
          "*://*.google.com.qa/*"
          "*://*.google.ro/*"
          "*://*.google.ru/*"
          "*://*.google.rw/*"
          "*://*.google.com.sa/*"
          "*://*.google.com.sb/*"
          "*://*.google.sc/*"
          "*://*.google.se/*"
          "*://*.google.com.sg/*"
          "*://*.google.sh/*"
          "*://*.google.si/*"
          "*://*.google.sk/*"
          "*://*.google.com.sl/*"
          "*://*.google.sn/*"
          "*://*.google.so/*"
          "*://*.google.sm/*"
          "*://*.google.sr/*"
          "*://*.google.st/*"
          "*://*.google.com.sv/*"
          "*://*.google.td/*"
          "*://*.google.tg/*"
          "*://*.google.co.th/*"
          "*://*.google.com.tj/*"
          "*://*.google.tl/*"
          "*://*.google.tm/*"
          "*://*.google.tn/*"
          "*://*.google.to/*"
          "*://*.google.com.tr/*"
          "*://*.google.tt/*"
          "*://*.google.com.tw/*"
          "*://*.google.co.tz/*"
          "*://*.google.com.ua/*"
          "*://*.google.co.ug/*"
          "*://*.google.co.uk/*"
          "*://*.google.com.uy/*"
          "*://*.google.co.uz/*"
          "*://*.google.com.vc/*"
          "*://*.google.co.ve/*"
          "*://*.google.vg/*"
          "*://*.google.co.vi/*"
          "*://*.google.com.vn/*"
          "*://*.google.vu/*"
          "*://*.google.ws/*"
          "*://*.google.rs/*"
          "*://*.google.co.za/*"
          "*://*.google.co.zm/*"
          "*://*.google.co.zw/*"
          "*://*.google.cat/*"
        ];
        platforms = platforms.all;
      };
    };
    "linkhints" = buildMozillaXpiAddon {
      pname = "linkhints";
      version = "1.4.0";
      addonId = "linkhints@lydell.github.io";
      url = "https://addons.mozilla.org/firefox/downloads/file/4973478/linkhints-1.4.0.xpi";
      sha256 = "b83543830e6bdbb767b756cbd8b31c0445ac762882c0169dce88c852cd485cec";
      meta = with lib;
      {
        homepage = "https://lydell.github.io/LinkHints";
        description = "Click with your keyboard.";
        license = licenses.mit;
        mozPermissions = [ "<all_urls>" "storage" ];
        platforms = platforms.all;
      };
    };
    "linkwarden" = buildMozillaXpiAddon {
      pname = "linkwarden";
      version = "1.5.7";
      addonId = "jordanlinkwarden@gmail.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5232170/linkwarden-1.5.7.xpi";
      sha256 = "5704e21101186695b3da7ff5fdcd826ee4abbb96f87f303c73944f8e9aef7944";
      meta = with lib;
      {
        description = "The browser extension for Linkwarden.";
        license = licenses.agpl3Only;
        mozPermissions = [
          "storage"
          "scripting"
          "activeTab"
          "tabs"
          "bookmarks"
          "contextMenus"
        ];
        platforms = platforms.all;
      };
    };
    "livetl" = buildMozillaXpiAddon {
      pname = "livetl";
      version = "10.0.3";
      addonId = "{ae865fed-3ca7-4701-bb86-f129e77deef5}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5297570/livetl-10.0.3.xpi";
      sha256 = "8e08f0be656c61c91ee25d42a9d00c93bc5b7408907d39f1986364527a1008f4";
      meta = with lib;
      {
        homepage = "https://livetl.app/";
        description = "Get live translations for YouTube and Twitch streams, crowdsourced from multilingual viewers!";
        license = licenses.agpl3Only;
        mozPermissions = [
          "storage"
          "webRequest"
          "webRequestBlocking"
          "https://www.youtube.com/*?*"
          "https://www.youtube.com/youtubei/v1/live_chat/get_live_chat/*"
          "https://www.youtube.com/youtubei/v1/live_chat/get_live_chat_replay/*"
          "https://www.twitch.tv/*"
          "https://www.youtube.com/live_chat*"
          "https://www.youtube.com/live_chat_replay*"
          "https://studio.youtube.com/live_chat*"
          "https://studio.youtube.com/live_chat_replay*"
          "https://www.youtube.com/error*?*"
        ];
        platforms = platforms.all;
      };
    };
    "llmfeeder" = buildMozillaXpiAddon {
      pname = "llmfeeder";
      version = "2.2.1";
      addonId = "llmfeeder@j47.in";
      url = "https://addons.mozilla.org/firefox/downloads/file/4963096/llmfeeder-2.2.1.xpi";
      sha256 = "ccd0c9d7ae7cb2fd5c1f40dd8d28a27989e84f676c796b76123b27afa4819bdd";
      meta = with lib;
      {
        homepage = "https://github.com/jatinkrmalik/LLMFeeder";
        description = "Convert any webpage to clean Markdown for ChatGPT, Claude &amp; Gemini. Multi-tab copy, token counter. 100% private.";
        license = licenses.mit;
        mozPermissions = [
          "activeTab"
          "tabs"
          "clipboardWrite"
          "storage"
          "scripting"
          "contextMenus"
          "menus"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "load-reddit-images-directly" = buildMozillaXpiAddon {
      pname = "load-reddit-images-directly";
      version = "2.1";
      addonId = "{4c421bb7-c1de-4dc6-80c7-ce8625e34d24}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5427315/load_reddit_images_directly-2.1.xpi";
      sha256 = "9d69bdf4c1c57a890979e067c4a4113744b2cc4f24a066e812f23246a468f62f";
      meta = with lib;
      {
        homepage = "https://github.com/nopperl/load-reddit-images-directly";
        description = "Loads reddit images directly instead of redirecting to the HTML page containing the image. This works for i.redd.it, preview.redd.it, external-preview.redd.it and www.reddit.com/media urls.";
        license = licenses.mpl20;
        mozPermissions = [
          "activeTab"
          "storage"
          "webRequest"
          "webRequestBlocking"
          "*://i.redd.it/*"
          "*://external-preview.redd.it/*"
          "*://preview.redd.it/*"
          "*://cf.preview.redd.it/*"
          "*://media.redd.it/*"
          "*://www.reddit.com/*"
          "*://www.reddit.com/r/*"
        ];
        platforms = platforms.all;
      };
    };
    "localcdn" = buildMozillaXpiAddon {
      pname = "localcdn";
      version = "2.6.88";
      addonId = "{b86e4813-687a-43e6-ab65-0bde4ab75758}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5503960/localcdn_fork_of_decentraleyes-2.6.88.xpi";
      sha256 = "b4a901fc53087393f9a02608aa67a9f081560f7889763da24f35b93dbfedc83f";
      meta = with lib;
      {
        homepage = "https://www.localcdn.org";
        description = "Emulates remote frameworks (e.g. jQuery, Bootstrap, AngularJS) and delivers them as local resource. Prevents unnecessary 3rd party requests to Google, StackPath, MaxCDN and more. Prepared rules for uBlock Origin/uMatrix.";
        license = licenses.mpl20;
        mozPermissions = [
          "*://*/*"
          "privacy"
          "storage"
          "webNavigation"
          "webRequest"
          "webRequestBlocking"
        ];
        platforms = platforms.all;
      };
    };
    "lockedin-yt" = buildMozillaXpiAddon {
      pname = "lockedin-yt";
      version = "1.2.9";
      addonId = "kartik@lockedin.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5475316/lockedin_yt-1.2.9.xpi";
      sha256 = "c979955abd0f684ec9927cb14ef7ffc88f3e6ef41ff425814c7ba0aa375a4a68";
      meta = with lib;
      {
        homepage = "https://kartikrashmin.github.io/LockedIn-YT/";
        description = "Stop doomscrolling. Hide YouTube Shorts, feeds, and comments. Block the algorithm and stay LockedIn on what matters.";
        mozPermissions = [
          "storage"
          "alarms"
          "declarativeNetRequest"
          "*://www.youtube.com/*"
          "*://m.youtube.com/*"
          "*://youtube.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "lovely-forks" = buildMozillaXpiAddon {
      pname = "lovely-forks";
      version = "3.7.4";
      addonId = "github-forks-addon@musicallyut.in";
      url = "https://addons.mozilla.org/firefox/downloads/file/4863232/lovely_forks-3.7.4.xpi";
      sha256 = "16e8139fc8429c8ce30660f94ed573d9c0fd94763dc4953f6144468602d29fca";
      meta = with lib;
      {
        homepage = "https://github.com/musically-ut/lovely-forks";
        description = "Show notable forks of Github projects.";
        license = licenses.mpl20;
        mozPermissions = [ "storage" "*://github.com/*" ];
        platforms = platforms.all;
      };
    };
    "mailvelope" = buildMozillaXpiAddon {
      pname = "mailvelope";
      version = "6.3.0";
      addonId = "jid1-AQqSMBYb0a8ADg@jetpack";
      url = "https://addons.mozilla.org/firefox/downloads/file/4846833/mailvelope-6.3.0.xpi";
      sha256 = "314014dcecc448958713dce4bb2972321f3fe27c63ef6e6ead20e8b8503926ec";
      meta = with lib;
      {
        homepage = "https://www.mailvelope.com/";
        description = "Protect your email conversations and attachments on Gmail, Nextcloud, Outlook and more with PGP and end-to-end encryption.";
        license = licenses.gpl3;
        mozPermissions = [
          "alarms"
          "identity"
          "scripting"
          "storage"
          "tabs"
          "webNavigation"
        ];
        platforms = platforms.all;
      };
    };
    "mal-sync" = buildMozillaXpiAddon {
      pname = "mal-sync";
      version = "0.13.0";
      addonId = "{c84d89d9-a826-4015-957b-affebd9eb603}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5211961/mal_sync-0.13.0.xpi";
      sha256 = "fc249ab022b91f08846be13d5ff7a12178f293db158bdb37365194296a92b88f";
      meta = with lib;
      {
        homepage = "https://github.com/lolamtisch/MALSync";
        description = "MAL-Sync enables automatic episode tracking between MyAnimeList/Anilist/Kitsu/Simkl and multiple anime streaming websites.";
        license = licenses.gpl3;
        mozPermissions = [
          "storage"
          "alarms"
          "notifications"
          "declarativeNetRequestWithHostAccess"
          "*://myanimelist.net/anime/*"
          "*://myanimelist.net/manga/*"
          "*://myanimelist.net/animelist/*"
          "*://myanimelist.net/mangalist/*"
          "*://myanimelist.net/anime.php?id=*"
          "*://myanimelist.net/manga.php?id=*"
          "*://myanimelist.net/character/*"
          "*://myanimelist.net/people/*"
          "*://myanimelist.net/search/*"
          "*://malsync.moe/mal/oauth*"
          "*://malsync.moe/anilist/oauth*"
          "*://malsync.moe/mangabaka/oauth*"
          "*://malsync.moe/animeoshi/oauth*"
          "*://malsync.moe/shikimori/oauth*"
          "*://anilist.co/*"
          "*://kitsu.app/*"
          "*://mangabaka.org/*"
          "*://simkl.com/*"
          "*://malsync.moe/pwa*"
          "*://mangadex.org/*"
          "*://*.www.turkanime.tv/video/*"
          "*://*.www.turkanime.tv/anime/*"
          "*://*.www.turkanime.net/video/*"
          "*://*.www.turkanime.net/anime/*"
          "*://*.www.turkanime.co/video/*"
          "*://*.www.turkanime.co/anime/*"
          "*://app.emby.media/*"
          "*://app.emby.tv/*"
          "*://*.animeflv.net/anime/*"
          "*://*.animeflv.net/ver/*"
          "*://jkanime.net/*"
          "*://proxer.me/*"
          "*://proxer.net/*"
          "*://*.kaa.lt/*"
          "*://*.kaa.si/*"
          "*://*.kaa.to/*"
          "*://*.kaa.rs/*"
          "*://*.kickassanime.cx/*"
          "*://shinden.pl/episode/*"
          "*://shinden.pl/series/*"
          "*://shinden.pl/titles/*"
          "*://shinden.pl/epek/*"
          "*://*.voir-anime.to/*"
          "*://www.viz.com/*"
          "*://www.animezone.pl/odcinki/*"
          "*://www.animezone.pl/odcinek/*"
          "*://www.animezone.pl/anime/*"
          "*://anime-odcinki.pl/anime/*"
          "*://serimanga.com/*"
          "*://mangadenizi.com/*"
          "*://*.mangadenizi.net/*"
          "*://moeclip.com/*"
          "*://tmofans.com/*"
          "*://lectortmo.com/*"
          "*://visortmo.com/*"
          "*://gastronomiaporpaises.com/*"
          "*://releasingcars.com/*"
          "*://mundorecetascuriosas.com/*"
          "*://lupitaalosfogones.com/*"
          "*://cocinarporelmundo.com/*"
          "*://disfrutacocina.com/*"
          "*://recetascuriosas.com/*"
          "*://lacocinadelupita.com/*"
          "*://mynewsrecipes.com/*"
          "*://recipestravelworld.com/*"
          "*://recipestraveling.com/*"
          "*://recetaspaises.com/*"
          "*://worldrecipesu.com/*"
          "*://techinroll.com/*"
          "*://vsrecipes.com/*"
          "*://mygamesinfo.com/*"
          "*://gamesnk.com/*"
          "*://otakuworldgames.com/*"
          "*://animalcanine.com/*"
          "*://cook2love.com/*"
          "*://wtechnews.com/*"
          "*://animationforyou.com/*"
          "*://fanaticmanga.com/*"
          "*://mistermanga.com/*"
          "*://enginepassion.com/*"
          "*://motornk.com/*"
          "*://recipesnk.com/*"
          "*://panicmanga.com/*"
          "*://worldmangas.com/*"
          "*://anitoc.com/*"
          "*://cookerready.com/*"
          "*://cooker2love.com/*"
          "*://infopetworld.com/*"
          "*://infogames2you.com/*"
          "*://almtechnews.com/*"
          "*://animation2you.com/*"
          "*://recipesdo.com/*"
          "*://vgmotor.com/*"
          "*://myotakuinfo.com/*"
          "*://otakworld.com/*"
          "*://cookermania.com/*"
          "*://motorbakery.com/*"
          "*://recipesist.com/*"
          "*://motorpi.com/*"
          "*://dariusmotor.com/*"
          "*://recipesaniki.com/*"
          "*://cocinaconlupita.com/*"
          "*://recetasdelupita.com/*"
          "*://gamesxo.com/*"
          "*://fitfooders.com/*"
          "*://checkingcars.com/*"
          "*://keepfooding.com/*"
          "*://feelthecook.com/*"
          "*://recetchef.com/*"
          "*://motoroilblood.com/*"
          "*://anisurion.com/*"
          "*://recipescoaching.com/*"
          "*://anitirion.com/*"
          "*://cookernice.com/*"
          "*://animalsside.com/*"
          "*://paleomotor.com/*"
          "*://otakunice.com/*"
          "*://sucrecipes.com/*"
          "*://recetasviaje.com/*"
          "*://animalslegacy.com/*"
          "*://worldcuisineis.com/*"
          "*://eligeunnombre.com/*"
          "*://cyclingresolution.com/*"
          "*://comollamarle.com/*"
          "*://fashionandcomplements.com/*"
          "*://gamesnacion.com/*"
          "*://topamotor.com/*"
          "*://motorwithpassion.com/*"
          "*://gamesnewses.com/*"
          "*://technewsroll.com/*"
          "*://infonombre.com/*"
          "*://animationdraw.com/*"
          "*://recetasdegina.com/*"
          "*://mislyfashion.com/*"
          "*://techingro.com/*"
          "*://motoralm.com/*"
          "*://tocanimation.com/*"
          "*://letsmotorgo.com/*"
          "*://zonatmo.com/*"
          "*://*.japscan.ws/*"
          "*://www.hulu.com/*"
          "*://www.hidive.com/*"
          "*://mangakatana.com/manga/*"
          "*://animexin.vip/*"
          "*://animexin.xyz/*"
          "*://animexinax.com/*"
          "*://animexin.top/*"
          "*://animexin.dev/*"
          "*://monoschinos.com/*"
          "*://monoschinos2.com/*"
          "*://smotret-anime.org/*"
          "*://smotret-anime.online/*"
          "*://smotret-anime.com/*"
          "*://anime365.ru/*"
          "*://anime-365.ru/*"
          "*://smotret-anime.ru/*"
          "*://smotretanime.ru/*"
          "*://smotret-anime.app/*"
          "*://animefire.net/*"
          "*://animefire.plus/*"
          "*://otakufr.co/*"
          "*://otakufr.cc/*"
          "*://mangatx.com/*"
          "*://manhuafast.com/*"
          "*://tranimeizle.net/*"
          "*://www.tranimeizle.net/*"
          "*://tranimeizle.co/*"
          "*://www.tranimeizle.co/*"
          "*://*.tranimeizle.top/*"
          "*://tranimeizle.io/*"
          "*://www.tranimeizle.io/*"
          "*://tranimeizle.live/*"
          "*://www.tranimeizle.live/*"
          "*://furyosociety.com/*"
          "*://www.animeid.tv/*"
          "*://myanimelist.net/anime/*/*/episode/*"
          "*://*.animeunity.it/anime/*"
          "*://*.animeunity.tv/anime/*"
          "*://*.animeunity.cc/anime/*"
          "*://*.animeunity.to/anime/*"
          "*://*.animeunity.so/anime/*"
          "*://*.animeunity.co/anime/*"
          "*://*.mangahere.cc/manga/*"
          "*://*.fanfox.net/manga/*"
          "*://*.mangafox.la/manga/*"
          "*://desu-online.pl/*"
          "*://wuxiaworld.site/novel/*"
          "*://lynxscans.com/*"
          "*://reader.deathtollscans.net/*"
          "*://manhuaplus.com/manga*"
          "*://readm.org/manga/*"
          "*://www.readm.org/manga/*"
          "*://*.readm.today/manga/*"
          "*://tioanime.com/anime/*"
          "*://tioanime.com/ver/*"
          "*://*.okanime.com/animes/*"
          "*://*.okanime.com/movies/*"
          "*://*.okanime.tv/animes/*"
          "*://*.okanime.tv/movies/*"
          "*://an1me.nl/*"
          "*://an1me.to/*"
          "*://mangajar.com/manga/*"
          "*://mangajar.pro/manga/*"
          "*://*.otakustv.com/anime/*"
          "*://demo.komga.org/*"
          "*://animewho.com/*"
          "*://fumetsu.pl/anime/*"
          "*://frixysubs.pl/*"
          "*://guya.moe/*"
          "*://cubari.moe/*"
          "*://guya.cubari.moe/*"
          "*://mangahub.io/*"
          "*://readmanhua.net/manga*"
          "*://immortalupdates.com/manga*"
          "*://lhtranslation.net/manga*"
          "*://mangas-origines.fr/oeuvre*"
          "*://disasterscans.com/*"
          "*://betteranime.net/anime/*"
          "*://*.manga.bilibili.com/*"
          "*://mangareader.to/*"
          "*://animeonsen.xyz/*"
          "*://www.animeonsen.xyz/*"
          "*://*.animetoast.cc/*"
          "*://*.animeworld.tv/play/*"
          "*://*.animeworld.so/play/*"
          "*://*.animeworld.ac/play/*"
          "*://mangabuddy.com/*"
          "*://vvww.toonanime.cc/*"
          "*://*.adkami.com/*"
          "*://kaguya.app/*"
          "*://hdrezka.ag/animation/*"
          "*://animationdigitalnetwork.fr/*"
          "*://animationdigitalnetwork.de/*"
          "*://animationdigitalnetwork.com/*"
          "*://aniyan.net/*"
          "*://docchi.pl/*"
          "*://www.animelon.com/*"
          "*://animelon.com/*"
          "*://anime-sama.tv/*"
          "*://anime-sama.si/*"
          "*://anime-sama.to/*"
          "*://anime-sama.org/*"
          "*://anime-sama.fr/*"
          "*://projectsuki.com/*"
          "*://animebuff.ru/anime/*"
          "*://www.animeonegai.com/*"
          "*://*.animeko.co/*"
          "*://animego.me/anime/*"
          "*://*.luciferdonghua.in/*"
          "*://*.luciferdonghua.co.in/*"
          "*://neoxscans.com/*"
          "*://*.neoxscans.net/*"
          "*://www.hinatasoul.com/anime*"
          "*://www.hinatasoul.com/videos/*"
          "*://ogladajanime.pl/*"
          "*://hachi.moe/*"
          "*://witanime.sbs/*"
          "*://witanime.pics/*"
          "*://suwayomi-webui-preview.github.io/*"
          "*://manhuaus.com/*"
          "*://*.taiyo.moe/*"
          "*://*.animesonline.in/*"
          "*://latanime.org/*"
          "*://*.mangaread.org/manga/*"
          "*://demo.kavitareader.com/*"
          "*://aninexus.to/*"
          "*://*.anidream.cc/*"
          "*://*.openload.co/*"
          "*://*.openload.pw/*"
          "*://*.streamango.com/*"
          "*://*.mp4upload.com/*"
          "*://*.static.crunchyroll.com/*"
          "*://*.vidstreaming.io/*"
          "*://*.gcloud.live/*"
          "*://*.oload.tv/*"
          "*://*.mail.ru/*"
          "*://*.myvi.ru/*"
          "*://*.myvi.tv/*"
          "*://*.sibnet.ru/*"
          "*://*.tune.pk/*"
          "*://*.href.li/*"
          "*://*.vk.com/*"
          "*://*.vk.ru/*"
          "*://*.vkvideo.ru/*"
          "*://*.cloudvideo.tv/*"
          "*://*.fembed.net/*"
          "*://*.fembed.com/*"
          "*://*.feurl.com/*"
          "*://*.embedsito.com/v/*"
          "*://*.fcdn.stream/v/*"
          "*://*.fcdn.stream/e/*"
          "*://*.vaplayer.xyz/v/*"
          "*://*.vaplayer.xyz/e/*"
          "*://*.femax20.com/v/*"
          "*://*.femax20.com/e/*"
          "*://*.fplayer.info/*"
          "*://*.dutrag.com/*"
          "*://*.diasfem.com/*"
          "*://*.fembed-hd.com/*"
          "*://*.fembed9hd.com/*"
          "*://suzihaza.com/v/*"
          "*://vanfem.com/v/*"
          "*://*.yourupload.com/*"
          "*://*.vidlox.me/*"
          "*://*.kwik.cx/*"
          "*://*.kwik.si/*"
          "*://*.mewcdn.online/*"
          "*://*.mega.nz/*"
          "*://*.animeflv.net/*"
          "*://*.jwplayerhls.com/*"
          "*://playnixes.com/*"
          "*://*.hqq.tv/*"
          "*://waaw.tv/*"
          "*://*.jkanime.net/*"
          "*://*.ok.ru/*"
          "*://*.novelplanet.me/*"
          "*://*.stream.proxer.me/*"
          "*://*.stream-service.proxer.me/*"
          "*://verystream.com/*"
          "*://*.animeultima.eu/e/*"
          "*://*.animeultima.eu/faststream/*"
          "*://*.animeultima.to/e/*"
          "*://*.animeultima.to/faststream/*"
          "*://*.vidoza.net/*"
          "*://*.videzz.net/*"
          "*://gounlimited.to/*"
          "*://www.ani-stream.com/*"
          "*://animedaisuki.moe/embed/*"
          "*://www.dailymotion.com/embed/*"
          "*://geo.dailymotion.com/*"
          "*://vev.red/embed/*"
          "*://jwpstream.com/jwps/yplayer.php*"
          "*://www.vaplayer.xyz/v/*"
          "*://embed.mystream.to/*"
          "*://*.bitchute.com/embed/*"
          "*://*.streamcherry.com/embed/*"
          "*://*.clipwatching.com/*"
          "*://*.flix555.com/*"
          "*://ebd.cda.pl/*"
          "*://www.lycoris.cafe/*"
          "*://*.replay.watch/*"
          "*://*.playhydrax.com/*"
          "*://hydrax.net/*"
          "*://*.geoip.redirect-ads.com/*"
          "*://*.streamium.xyz/*"
          "*://kodikplayer.com/*"
          "*://aniboom.one/*"
          "*://x.anizium.co/*"
          "*://smotret-anime.org/translations/embed/*"
          "*://anime365.ru/translations/embed/*"
          "*://anime-365.ru/translations/embed/*"
          "*://smotret-anime.online/translations/embed/*"
          "*://smotret-anime.com/translations/embed/*"
          "*://smotret-anime.ru/translations/embed/*"
          "*://smotretanime.ru/translations/embed/*"
          "*://smotret-anime.app/translations/embed/*"
          "*://*.pstream.net/e/*"
          "*://fusevideo.net/e/*"
          "*://*.moeclip.com/v/*"
          "*://*.moeclip.com/embed/*"
          "*://*.mixdrop.co/e/*"
          "*://*.mixdrop.to/e/*"
          "*://*.mdbekjwqa.pw/e/*"
          "*://*.mdfx9dc8n.net/e/*"
          "*://*.mdzsmutpcvykb.net/e/*"
          "*://*.mixdropjmk.pw/e/*"
          "*://*.mixdrop21.net/e/*"
          "*://*.mixdrop.si/e/*"
          "*://*.mixdrop.sx/e/*"
          "*://*.mixdrop.ps/e/*"
          "*://*.mixdrop.my/e/*"
          "*://*.mixdrop.sn/e/*"
          "*://*.mixdrop.cv/e/*"
          "*://*.md3b0j6hj.com/e/*"
          "*://*.m1xdrop.net/e/*"
          "*://*.m1xdrop.com/e/*"
          "*://*.m1xdrop.bz/e/*"
          "*://*.miixdrop.net/e/*"
          "*://*.miiiixdrop.net/e/*"
          "*://*.miixdrop.com/e/*"
          "*://*.miixdrop.top/e/*"
          "*://*.mxdrop.top/e/*"
          "*://*.mxdrop.click/e/*"
          "*://gdriveplayer.me/embed*"
          "*://sendvid.net/v/*"
          "*://sendvid.com/embed/*"
          "*://streamz.cc/*"
          "*://*.vidbem.com/embed-*"
          "*://*.letsupload.co/*/mediaplayer/*/_embed.php?*"
          "*://streamtape.com/*"
          "*://streamtape.net/*"
          "*://streamtape.xyz/*"
          "*://streamtape.to/*"
          "*://strcloud.in/*"
          "*://strcloud.link/*"
          "*://streamta.pe/*"
          "*://strtape.tech/*"
          "*://strtapeadblock.club/*"
          "*://strtapeadblock.me/*"
          "*://streamta.site/*"
          "*://scloud.online/*"
          "*://strtpe.link/*"
          "*://stape.me/*"
          "*://stape.fun/*"
          "*://streamtapeadblock.art/*"
          "*://reproductor.monoschinos.com/*"
          "*://uptostream.com/iframe/*"
          "*://easyload.io/e/*"
          "*://*.googleusercontent.com/gadgets/*"
          "*://animedesu.pl/player/desu.php?v=*"
          "*://animevost.org/frame5.php?play=*"
          "*://*.okanime.com/cdn/*/embed/?*"
          "*://*.gogo-stream.com/*"
          "*://*.gogo-play.net/*"
          "*://*.streamani.net/*"
          "*://*.goload.pro/*"
          "*://*.goload.io/*"
          "*://*.gogoplay1.com/*"
          "*://*.gogoplay.io/*"
          "*://*.gogohd.net/*"
          "*://*.playtaku.net/*"
          "*://*.playtaku.online/*"
          "*://*.goone.pro/*"
          "*://*.embtaku.pro/*"
          "*://*.embtaku.com/*"
          "*://*.s3taku.com/*"
          "*://*.s3embtaku.pro/*"
          "*://vivo.sx/embed/*"
          "*://vidstream.pro/embed/*"
          "*://vidstream.pro/e/*"
          "*://vizcloud.online/embed/*"
          "*://vizcloud.online/e/*"
          "*://vidplay.site/e/*"
          "*://vidplay.lol/e/*"
          "*://vidplay.online/e/*"
          "*://vid142.site/e/*"
          "*://vid1a52.site/e/*"
          "*://vid2a41.site/e/*"
          "*://streamsb.net/*"
          "*://streamsb.com/*"
          "*://sbembed.com/*"
          "*://sbembed1.com/*"
          "*://sbvideo.net/*"
          "*://sbplay.org/*"
          "*://sbplay.one/*"
          "*://sbplay1.com/*"
          "*://sbplay2.com/*"
          "*://embedsb.com/*"
          "*://watchsb.com/*"
          "*://sbfull.com/e/*"
          "*://ssbstream.net/*"
          "*://streamsss.net/*"
          "*://sbanh.com/e/*"
          "*://sblongvu.com/e/*"
          "*://sbchill.com/e/*"
          "*://sbone.pro/e/*"
          "*://sbani.pro/e/*"
          "*://dood.to/*"
          "*://dood.watch/*"
          "*://doodstream.com/*"
          "*://dood.la/*"
          "*://dood.ws/e/*"
          "*://dood.sh/e/*"
          "*://dood.so/e/*"
          "*://dood.pm/e/*"
          "*://dood.wf/e/*"
          "*://dood.re/e/*"
          "*://dooood.com/e/*"
          "*://dood.li/e/*"
          "*://playmogo.com/e/*"
          "*://youtube.googleapis.com/embed/*drive.google.com*"
          "*://hdvid.tv/*"
          "*://vidfast.co/*"
          "*://supervideo.tv/*"
          "*://jetload.net/*"
          "*://saruch.co/*"
          "*://vidmoly.me/*"
          "*://vidmoly.to/*"
          "*://vidmoly.net/*"
          "*://vidmoly.biz/*"
          "*://voembed.net/*"
          "*://upstream.to/*"
          "*://abcvideo.cc/*"
          "*://aparat.cam/*"
          "*://www.aparat.com/video/video/embed/*"
          "*://vudeo.net/*"
          "*://voe.sx/e/*"
          "*://gamoneinterrupted.com/e/*"
          "*://crownmakermacaronicism.com/e/*"
          "*://cigarlessarefy.com/e/*"
          "*://strawberriesporail.com/e/*"
          "*://nonesnanking.com/e/*"
          "*://bradleyviewdoctor.com/e/*"
          "*://johntryopen.com/e/*"
          "*://brookethoughi.com/e/*"
          "*://ryanagoinvolve.com/e/*"
          "*://shannonpersonalcost.com/e/*"
          "*://brucevotewithin.com/e/*"
          "*://loriwithinfamily.com/e/*"
          "*://bethshouldercan.com/e/*"
          "*://sandratableother.com/e/*"
          "*://robertordercharacter.com/e/*"
          "*://maxfinishseveral.com/e/*"
          "*://alejandrocenturyoil.com/e/*"
          "*://heatherwholeinvolve.com/e/*"
          "*://richardsignfish.com/e/*"
          "*://diananatureforeign.com/e/*"
          "*://jilliandescribecompany.com/e/*"
          "*://lukesitturn.com/e/*"
          "*://mikaylaarealike.com/e/*"
          "*://christopheruntilpoint.com/e/*"
          "*://walterprettytheir.com/e/*"
          "*://crystaltreatmenteast.com/e/*"
          "*://myvidplay.com/e/*"
          "*://lauradaydo.com/e/*"
          "*://lancewhosedifficult.com/e/*"
          "*://dianaavoidthey.com/e/*"
          "*://jefferycontrolmodel.com/e/*"
          "*://jessicaclearout.com/e/*"
          "*://marissasharecareer.com/e/*"
          "*://charlestoughrace.com/e/*"
          "*://timmaybealready.com/e/*"
          "*://richardquestionbuilding.com/e/*"
          "*://charlessheimprove.com/e/*"
          "*://maryspecialwatch.com/e/*"
          "*://benjaminreducecommunity.com/e/*"
          "*://nicholasbreakplan.com/e/*"
          "*://rebeccasciencestreet.com/e/*"
          "*://ericeastweight.com/e/*"
          "*://kathyinformationwhether.com/e/*"
          "*://bryantenunder.com/e/*"
          "*://vickisaveworker.com/e/*"
          "*://rebeccacostthousand.com/e/*"
          "*://jessicayeahcatch.com/e/*"
          "*://jeanprofessorcentral.com/e/*"
          "*://juliewomanwish.com/e/*"
          "*://garylargeavailable.com/e/*"
          "*://jennifereconomicgive.com/e/*"
          "*://pamelachangemission.com/e/*"
          "*://matthewhotelscience.com/e/*"
          "*://jessicachoosemake.com/e/*"
          "*://stevenfamilyedge.com/e/*"
          "*://tracylocalschool.com/e/*"
          "*://eugenemakedraw.com/e/*"
          "*://johnfullwonder.com/e/*"
          "*://jamesbornmain.com/e/*"
          "*://jeremyparticipantanything.com/e/*"
          "*://teresapoliticallearn.com/e/*"
          "*://derricknationtop.com/e/*"
          "*://ashleyhardat.com/e/*"
          "*://shanelocaldog.com/e/*"
          "*://shannoncoldalready.com/e/*"
          "*://nxload.com/*"
          "*://uqload.com/*"
          "*://uqload.is/*"
          "*://evoload.io/*"
          "*://vidnethub.net/*"
          "*://vidco.pro/*"
          "*://krussdomi.com/*"
          "*://*.animeshouse.net/gcloud/*"
          "*://*.animeshouse.net/playerBlue/*"
          "*://*.animeshouse.net/mp4/*"
          "*://*.animeshouse.net/ah-clp-new/*"
          "*://animato.me/embed/*"
          "*://kimanime.ru/AnimeIframe/*"
          "*://*.rapid-cloud.co/*"
          "*://videovard.sx/*"
          "*://videovard.to/*"
          "*://streamlare.com/e/*"
          "*://betteranime.net/player*"
          "*://streamzz.to/*"
          "*://protonvideo.to/iframe/*"
          "*://ninjastream.to/watch/*"
          "*://harajuku.pl/*"
          "*://vupload.com/*"
          "*://*.turkanime.net/player/*"
          "*://*.turkanime.co/player/*"
          "*://*.turkanime.co/embed/*"
          "*://odnoklassniki.ru/*"
          "*://uploads.mobi/*"
          "*://iframe.mediadelivery.net/embed/*"
          "*://*.yfvf.com/*"
          "*://waaw.to/*"
          "*://suzihaza.com/*"
          "*://*.solidfiles.com/*"
          "*://www.animeworld.tv/api/episode/serverPlayerAnimeWorld?id=*"
          "*://www.animeworld.so/api/episode/serverPlayerAnimeWorld?id=*"
          "*://www.animeworld.ac/api/episode/serverPlayerAnimeWorld?id=*"
          "*://filemoon.sx/e/*"
          "*://filemoon.sx/lol/*"
          "*://filemoon.top/e/*"
          "*://filemoon.top/lol/*"
          "*://fmoonembed.pro/e/*"
          "*://fmoonembed.pro/lol/*"
          "*://1azayf9w.xyz/e/*"
          "*://1azayf9w.xyz/lol/*"
          "*://z7ihwgqj.fun/*"
          "*://pqham.com/*"
          "*://mb.toonanime.xyz/dist/*"
          "*://aniyan.net/jwplayer/*"
          "*://*.googlevideo.com/videoplayback?*"
          "*://animenosub.upn.one/#*"
          "*://nova.upn.one/*"
          "*://*.streamhide.to/e/*"
          "*://megacloud.tv/*"
          "*://megacloud.club/*"
          "*://megacloud.blog/*"
          "*://vixcloud.cc/*"
          "*://vixcloud.co/*"
          "*://*.4shared.com/*"
          "*://*.videa.hu/*"
          "*://*.soraplay.xyz/*"
          "*://streamwish.to/e/*"
          "*://sfastwish.com/e/*"
          "*://awish.pro/e/*"
          "*://hlswish.com/e/*"
          "*://swishsrv.com/e/*"
          "*://alions.pro/v/*"
          "*://megaf.cc/e/*"
          "*://rogeriobetin.com/*"
          "*://api.anivideo.net/*"
          "*://listeamed.net/*"
          "*://oneupload.to/*"
          "*://*.ansembed.net/*"
          "*://*.embed4me.com/*"
          "*://*.minochinos.com/*"
          "*://player.vimeo.com/*"
          "*://rumble.com/embed/*"
          "*://dhtpre.com/*"
          "*://*.bunniescdn.online/*"
          "*://boosterx.stream/*"
          "*://player.zilla-networks.com/*"
          "*://*.anizmplayer.com/*"
          "*://loadx.ws/*"
          "*://odysee.com/*"
          "*://emturbovid.com/*"
          "*://*.upns.live/*"
          "*://*.p2pstream.vip/*"
          "*://zencloudz.cc/*"
          "*://*.playerp2p.live/*"
          "*://*.rpmvip.com/*"
          "*://callistanise.com/*"
          "*://allanime.day/*"
          "*://allanime.uns.bio/*"
        ];
        platforms = platforms.all;
      };
    };
    "markdownload" = buildMozillaXpiAddon {
      pname = "markdownload";
      version = "3.2.0";
      addonId = "{1c5e4c6f-5530-49a3-b216-31ce7d744db0}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4006297/markdownload-3.2.0.xpi";
      sha256 = "d5df4544d1775242872cb3be968188ba281684d5b741da45392b4364278d7119";
      meta = with lib;
      {
        homepage = "https://github.com/deathau/markdown-clipper";
        description = "This extension works like a web clipper, but it downloads articles in a markdown format. Turndown and Readability.js are used as core libraries. It is not guaranteed to work with all websites.";
        license = licenses.asl20;
        mozPermissions = [
          "<all_urls>"
          "activeTab"
          "downloads"
          "storage"
          "contextMenus"
          "clipboardWrite"
        ];
        platforms = platforms.all;
      };
    };
    "masked-email-manager" = buildMozillaXpiAddon {
      pname = "masked-email-manager";
      version = "1.8.0";
      addonId = "{c48d361c-1173-11ee-be56-0242ac120002}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5232077/masked_email_manager-1.8.0.xpi";
      sha256 = "a68fa3c742588c62af04c6662bdea7f0d7e49b1c3d5c2dc7fda8b68c835fe9d7";
      meta = with lib;
      {
        description = "A web extension to manage your Fastmail masked emails";
        license = licenses.mit;
        mozPermissions = [ "storage" "activeTab" ];
        platforms = platforms.all;
      };
    };
    "material-icons-for-github" = buildMozillaXpiAddon {
      pname = "material-icons-for-github";
      version = "1.19.1";
      addonId = "{eac6e624-97fa-4f28-9d24-c06c9b8aa713}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5508717/material_icons_for_github-1.19.1.xpi";
      sha256 = "cea753581a179dce1db5e3d2010a9affd5920733f68f279c3314fc55b1833ed7";
      meta = with lib;
      {
        homepage = "https://github.com/material-extensions/material-icons-browser-extension";
        description = "Replace the file/folder icons on github file browsers with icons representing the file's type and which tool it is used by.";
        license = licenses.mit;
        mozPermissions = [
          "storage"
          "activeTab"
          "scripting"
          "*://github.com/*"
          "*://bitbucket.org/*"
          "*://dev.azure.com/*"
          "*://*.visualstudio.com/*"
          "*://gitea.com/*"
          "*://gitlab.com/*"
          "*://gitee.com/*"
          "*://cnb.cool/*"
          "*://sourceforge.net/*"
          "*://codeberg.org/*"
          "*://tangled.org/*"
        ];
        platforms = platforms.all;
      };
    };
    "matte-black-red" = buildMozillaXpiAddon {
      pname = "matte-black-red";
      version = "2022.2.23";
      addonId = "{a7589411-c5f6-41cf-8bdc-f66527d9d930}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3913593/matte_black_red-2022.2.23.xpi";
      sha256 = "1dd32994ec6e006544efe15efcfa96145c929ff65366a05d3b5c0e44c6a59ac6";
      meta = with lib;
      {
        homepage = "https://elijahlopez.ca/";
        description = "A modern dark / Matte Black theme with a red accent color.\nClick my name for more accents (request if not available).";
        license = licenses.cc-by-nc-sa-30;
        mozPermissions = [];
        platforms = platforms.all;
      };
    };
    "maya-dark" = buildMozillaXpiAddon {
      pname = "maya-dark";
      version = "1.0";
      addonId = "{0f4f1bc1-0466-48f9-83a8-756f5f611c97}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3947037/maya_dark-1.0.xpi";
      sha256 = "d55ffe09d2e73735b0b8cc654894fddd30ef0a3b5589809364095c5e77239464";
      meta = with lib;
      {
        description = "Deep purple pink solid theme. Hopefully comfortable to use and fairly easy on the eyes.";
        license = licenses.cc-by-30;
        mozPermissions = [];
        platforms = platforms.all;
      };
    };
    "maya-light" = buildMozillaXpiAddon {
      pname = "maya-light";
      version = "1.0";
      addonId = "{80daef64-2ecc-4722-aab4-bc860d1578c7}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3947054/maya_light-1.0.xpi";
      sha256 = "611241d87321f7d1e86324f425eb0a8f6ef86a747c48bd3b38edd10eb7486276";
      meta = with lib;
      {
        description = "Soft pastel pink light theme with a few darker Evil maya accents. Fairly bright but should be comfortable for most users.";
        license = licenses.cc-by-30;
        mozPermissions = [];
        platforms = platforms.all;
      };
    };
    "media-url-timestamper" = buildMozillaXpiAddon {
      pname = "media-url-timestamper";
      version = "1.1.6";
      addonId = "mediaurltimestamper@kestrel";
      url = "https://addons.mozilla.org/firefox/downloads/file/4047192/media_url_timestamper-1.1.6.xpi";
      sha256 = "210100db6ab444639dbe1404e18cd08e66c3bd769312a62b8a0bec4b7a19515f";
      meta = with lib;
      {
        homepage = "https://github.com/nkestrel/mediaurltimestamper";
        description = "Remember audio/video playback position for later resuming without cookies, storage or logging in by automatically timestamping the address. Compatible with Youtube, SoundCloud, Invidious and others.";
        license = licenses.mpl20;
        mozPermissions = [
          "history"
          "storage"
          "contextMenus"
          "*://*.youtube.com/*"
          "*://*.twitch.tv/*"
          "*://*.facebook.com/*"
          "*://*.soundcloud.com/*"
          "*://*.vimeo.com/*"
          "*://*.vk.com/*"
          "*://*.nicovideo.jp/*"
          "*://*.aparat.com/*"
          "*://*.hearthis.at/*"
          "*://*.vidlii.com/*"
          "*://tube.cadence.moe/*"
          "*://*.utreon.com/*"
          "*://*.youtube-nocookie.com/*"
          "*://*.piped.video/*"
          "*://piped.tokhmi.xyz/*"
          "*://piped.moomoo.me/*"
          "*://piped.syncpundit.io/*"
          "*://piped.mha.fi/*"
          "*://watch.whatever.social/*"
          "*://piped.garudalinux.org/*"
          "*://y.rivo.lol/*"
          "*://efy.piped.pages.dev/*"
          "*://piped.daviteusz.eu/*"
          "*://yt.jae.fi/*"
          "*://il.ax/*"
          "*://piped.esmailelbob.xyz/*"
          "*://piped.projectsegfau.lt/*"
          "*://piped.privacydev.net/*"
          "*://piped.palveluntarjoaja.eu/*"
          "*://piped.smnz.de/*"
          "*://piped.adminforge.de/*"
          "*://piped.qdi.fi/*"
          "*://*.yewtu.be/*"
          "*://invidious.snopyta.org/*"
          "*://inv.riverside.rocks/*"
          "*://vid.puffyan.us/*"
          "*://invidious.flokinet.to/*"
          "*://inv.bp.projectsegfau.lt/*"
          "*://invidious.esmailelbob.xyz/*"
          "*://yt.artemislena.eu/*"
          "*://invidious.namazso.eu/*"
          "*://invidious.sethforprivacy.com/*"
          "*://invidious.baczek.me/*"
          "*://invidious.projectsegfau.lt/*"
          "*://invidious.weblibre.org/*"
          "*://invidious.nerdvpn.de/*"
          "*://invidio.xamh.de/*"
          "*://inv.vern.cc/*"
          "*://y.com.sb/*"
          "*://invidious.dhusch.de/*"
          "*://inv.odyssey346.dev/*"
          "*://youtube.076.ne.jp/*"
          "*://invidious.tiekoetter.com/*"
          "*://invidious.slipfox.xyz/*"
          "*://*.framatube.org/*"
          "*://*.bittube.video/*"
          "*://*.tilvids.com/*"
          "*://peertube.linuxrocks.online/*"
          "*://video.antopie.org/*"
          "*://*.odysee.com/*"
          "*://lbry.bcow.xyz/*"
          "*://odysee.076.ne.jp/*"
          "*://librarian.pussthecat.org/*"
          "*://lbry.projectsegfau.lt/*"
          "*://librarian.esmailelbob.xyz/*"
          "*://lbry.vern.cc/*"
          "*://lbry.slipfox.xyz/*"
          "*://lbry.sytes.net/*"
          "*://lbry.webhop.me/*"
          "*://lbry.mywire.org/*"
          "*://*.pbs.org/*"
          "*://*.dailymotion.com/*"
          "*://*.crunchyroll.com/*"
          "*://*.pbs.org/portalplayer/*"
          "*://*.dailymotion.com/embed*"
          "*://static.crunchyroll.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "merge-window" = buildMozillaXpiAddon {
      pname = "merge-window";
      version = "1.0.3resigned1";
      addonId = "{6d0b1446-4a7c-40e9-9bcf-568a8e26d00b}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4272427/merge_window-1.0.3resigned1.xpi";
      sha256 = "91d90941e189a0425872cfd2a929a5338099d27f0c3aad27a9dc6d66f01a1cb7";
      meta = with lib;
      {
        homepage = "https://github.com/jonathanKingston/merge-windows";
        description = "Merges the tabs from multiple windows together into one window.\n\nExtension won't show context menu item when there aren't more than one window of the same type to merge together.\n\nPrivate windows will only merge with private windows not normal.";
        license = licenses.mpl20;
        mozPermissions = [ "tabs" "contextMenus" ];
        platforms = platforms.all;
      };
    };
    "mergify" = buildMozillaXpiAddon {
      pname = "mergify";
      version = "1.12.3";
      addonId = "d1b33d6a57c463f0daef4abfb625edddd1c2d5d9@mergify.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5448832/mergify-1.12.3.xpi";
      sha256 = "7e39c70d5f930a6b2b595845d0e5b42854806681146de9415cc2bacf38767a84";
      meta = with lib;
      {
        description = "Mergify extension for GitHub";
        license = licenses.asl20;
        mozPermissions = [
          "https://github.com/*"
          "https://dashboard.mergify.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "metager-suche" = buildMozillaXpiAddon {
      pname = "metager-suche";
      version = "1.36";
      addonId = "firefoxextension@metager.de";
      url = "https://addons.mozilla.org/firefox/downloads/file/5420572/metager_suche-1.36.xpi";
      sha256 = "416a0b3324e96ffba7ca540a360f1fb6c84ac6b117dee83605dbe21f9af33868";
      meta = with lib;
      {
        homepage = "https://metager.org/kontakt";
        description = "Privacy has never been so easy. Sets MetaGer as your default search engine and manages search settings for you.";
        license = licenses.gpl3;
        mozPermissions = [
          "storage"
          "cookies"
          "webRequest"
          "declarativeNetRequestWithHostAccess"
          "alarms"
          "scripting"
          "https://metager.org/*"
          "https://metager.de/*"
          "https://metager.de/meta/settings"
          "https://metager.de/*/meta/settings"
          "https://metager.de/meta/settings?*"
          "https://metager.de/*/meta/settings?*"
          "https://metager.org/meta/settings"
          "https://metager.org/*/meta/settings"
          "https://metager.org/meta/settings?*"
          "https://metager.org/*/meta/settings?*"
          "https://metager.org/meta/meta.ger3?*"
          "https://metager.org/*/meta/meta.ger3?*"
          "https://metager.de/meta/meta.ger3?*"
          "https://metager.de/*/meta/meta.ger3?*"
        ];
        platforms = platforms.all;
      };
    };
    "metamask" = buildMozillaXpiAddon {
      pname = "metamask";
      version = "13.59.0.0";
      addonId = "webextension@metamask.io";
      url = "https://addons.mozilla.org/firefox/downloads/file/5354184/ether_metamask-13.59.0.0.xpi";
      sha256 = "faa20379505955b489fe7db929984545ea5de4c27391141c581bf77013339445";
      meta = with lib;
      {
        description = "The most secure wallet for crypto, NFTs, and DeFi, trusted by millions of users";
        mozPermissions = [
          "storage"
          "unlimitedStorage"
          "http://*/*"
          "https://*/*"
          "ws://*/*"
          "wss://*/*"
          "activeTab"
          "webRequest"
          "webRequestBlocking"
          "*://*.eth/"
          "notifications"
          "identity"
          "cookies"
          "file://*/*"
          "*://connect.trezor.io/*/popup.html*"
        ];
        platforms = platforms.all;
      };
    };
    "middle-mouse-button-scroll" = buildMozillaXpiAddon {
      pname = "middle-mouse-button-scroll";
      version = "0.3.2";
      addonId = "{b687f6ef-3299-4a75-8279-8b1c30dfcc9d}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3505309/middle_mouse_button_scroll-0.3.2.xpi";
      sha256 = "d21d29b29a7bd3fae5407d995737c4c41d66daf73729b88ad39d149223362412";
      meta = with lib;
      {
        homepage = "https://github.com/StoyanDimitrov/middle-mouse-button-scroll";
        description = "Scroll fast or precise through long documents with pressed middle mouse button";
        license = licenses.wtfpl;
        mozPermissions = [ "*://*/*" ];
        platforms = platforms.all;
      };
    };
    "modern-for-hacker-news" = buildMozillaXpiAddon {
      pname = "modern-for-hacker-news";
      version = "1.15";
      addonId = "{b9edf38a-e293-4606-a088-e63cd4e56d2d}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5462038/modern_for_hacker_news-1.15.xpi";
      sha256 = "f80d386f6ba262ecbe86131f1b9d67fd4bb42ba96d57db25ffe26bb2567de0ab";
      meta = with lib;
      {
        homepage = "https://www.modernhn.com";
        description = "A redesigned web interface for Hacker News. Enhance your Hacker News experience with a beautiful, clean, modern design that's fully customizable.";
        license = {
          shortName = "allrightsreserved";
          fullName = "All Rights Reserved";
          url = "https://en.wikipedia.org/w/index.php?title=All_rights_reserved&oldid=1101263186";
          free = false;
        };
        mozPermissions = [
          "activeTab"
          "storage"
          "unlimitedStorage"
          "*://news.ycombinator.com/*"
          "https://hacker-news.firebaseio.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "modern-for-wikipedia" = buildMozillaXpiAddon {
      pname = "modern-for-wikipedia";
      version = "1.25";
      addonId = "{e9090647-32ff-48e4-9c3c-1361e8fd270e}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4060590/modern_for_wikipedia-1.25.xpi";
      sha256 = "99ad4756585daaa4f6131d095fd1e49584733df88ef75c825e843e28ec0e61f6";
      meta = with lib;
      {
        homepage = "https://www.modernwiki.app";
        description = "A redesigned user interface for Wikipedia. Enhance your Wikipedia experience with a beautiful, clean, modern design that's fully customizable.";
        license = {
          shortName = "allrightsreserved";
          fullName = "All Rights Reserved";
          url = "https://en.wikipedia.org/w/index.php?title=All_rights_reserved&oldid=1101263186";
          free = false;
        };
        mozPermissions = [ "tabs" "storage" "*://*.wikipedia.org/*" ];
        platforms = platforms.all;
      };
    };
    "modrinthify" = buildMozillaXpiAddon {
      pname = "modrinthify";
      version = "1.7.3";
      addonId = "{5183707f-8a46-4092-8c1f-e4515bcebbad}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4604284/modrinthify-1.7.3.xpi";
      sha256 = "e28bfa56acc18c438dbe802b30e1d6f0d94a2d5dbba39a9c61eb417b20f54bd7";
      meta = with lib;
      {
        homepage = "https://github.com/devBoi76/modrinthify";
        description = "Automatically searches Modrinth for Curseforge mods and displays Modrinth notifications in the toolbar!";
        license = licenses.mit;
        mozPermissions = [
          "https://api.modrinth.com/v2/*"
          "storage"
          "alarms"
          "*://*.curseforge.com/minecraft/*"
          "*://*.spigotmc.org/*"
        ];
        platforms = platforms.all;
      };
    };
    "momentumdash" = buildMozillaXpiAddon {
      pname = "momentumdash";
      version = "2.29.0";
      addonId = "momentum@momentumdash.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5444874/momentumdash-2.29.0.xpi";
      sha256 = "3613509d78353d59dca026bb038e5cafec136389366a03c1fd107f206b5c13ca";
      meta = with lib;
      {
        homepage = "https://momentumdash.com";
        description = "Transform your browser into a beautifully designed tab that helps you feel calm, keep focus, and stay energized.";
        license = {
          shortName = "momentum";
          fullName = "Momentum Terms of Use";
          url = "https://momentumdash.com/legal";
          free = false;
        };
        mozPermissions = [
          "unlimitedStorage"
          "https://*.momentumdash.com/*"
          "alarms"
          "idle"
        ];
        platforms = platforms.all;
      };
    };
    "monochromate" = buildMozillaXpiAddon {
      pname = "monochromate";
      version = "1.5.5";
      addonId = "{cdf4f419-70fa-491b-abcb-14bc1ad3d36f}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5240543/monochromate-1.5.5.xpi";
      sha256 = "0a3e29e2f96c3aa8507c2cc19f551738fad6e90102dd6e61cc6d0fa489f0fda1";
      meta = with lib;
      {
        homepage = "https://monochromate.lirena.in/";
        description = "A browser extension that applies a grayscale filter to websites, reducing eye strain and helping prevent doomscrolling. Customize intensity, exclude sites, and browse more mindfully.";
        license = licenses.mit;
        mozPermissions = [
          "storage"
          "activeTab"
          "scripting"
          "alarms"
          "commands"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "mouse-pinch-to-zoom" = buildMozillaXpiAddon {
      pname = "mouse-pinch-to-zoom";
      version = "2.4.1";
      addonId = "mouse-pinch-to-zoom@niziolek.dev";
      url = "https://addons.mozilla.org/firefox/downloads/file/4123119/mouse_pinch_to_zoom-2.4.1.xpi";
      sha256 = "628e930159cd16e41c91cd51422c629f6aba02689f14f12275c5f72499843f53";
      meta = with lib;
      {
        description = "Zoom in on a specific part of the website, like you would with a touchpad gesture!";
        license = licenses.mpl20;
        mozPermissions = [ "storage" "notifications" "<all_urls>" ];
        platforms = platforms.all;
      };
    };
    "move-unloaded-tabs-for-tst" = buildMozillaXpiAddon {
      pname = "move-unloaded-tabs-for-tst";
      version = "2.4";
      addonId = "{731bf636-c808-4c86-b02f-af462eccc963}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3531247/move_unloaded_tabs_for_tst-2.4.xpi";
      sha256 = "9c1c5d8a8ae4a27428e7c1f7e8c1671b40bed388dafac35900f3b80c5118fa7b";
      meta = with lib;
      {
        homepage = "https://github.com/Lej77/move-unloaded-tabs-for-tree-style-tab";
        description = "Move tabs in the Tree Style Tab Sidebar without them becoming active.";
        license = licenses.gpl3;
        mozPermissions = [ "storage" ];
        platforms = platforms.all;
      };
    };
    "movie-web" = buildMozillaXpiAddon {
      pname = "movie-web";
      version = "1.1.4";
      addonId = "{b0a674f9-f848-9cfd-0feb-583d211308b0}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4286163/cfu_flix_movie_web_extension-1.1.4.xpi";
      sha256 = "bcd95a93684307bae03f02069ca519d115f279810de2011c62853d5fd5c5fb52";
      meta = with lib;
      {
        homepage = "https://e-z.bio/pnda";
        description = "Enhance your streaming experience with just one click\n\n• Greatly increase the list of sources available.\n• Start using the website without any friction.\n• Enjoy other supported websites or self-hosts.";
        license = licenses.mit;
        mozPermissions = [
          "storage"
          "declarativeNetRequest"
          "activeTab"
          "cookies"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "mtab" = buildMozillaXpiAddon {
      pname = "mtab";
      version = "1.13.6";
      addonId = "contact@maxhu.dev";
      url = "https://addons.mozilla.org/firefox/downloads/file/5175689/mtab-1.13.6.xpi";
      sha256 = "08a1dd87010fbcf12a3ee85a2517c781941d69f247b9e9b80a267a9aa73b297d";
      meta = with lib;
      {
        homepage = "https://mtab.maxhu.dev";
        description = "a simple configurable new tab extension";
        license = licenses.mit;
        mozPermissions = [ "storage" "bookmarks" ];
        platforms = platforms.all;
      };
    };
    "multi-account-containers" = buildMozillaXpiAddon {
      pname = "multi-account-containers";
      version = "8.4.1";
      addonId = "@testpilot-containers";
      url = "https://addons.mozilla.org/firefox/downloads/file/5272233/multi_account_containers-8.4.1.xpi";
      sha256 = "095d9d470158c2c09638b460dee0fca4489b9e47f512ea168d9498f964c79b64";
      meta = with lib;
      {
        homepage = "https://github.com/mozilla/multi-account-containers/#readme";
        description = "Firefox Multi-Account Containers lets you keep parts of your online life separated into color-coded tabs. Cookies are separated by container, allowing you to use the web with multiple accounts and integrate Mozilla VPN for an extra layer of privacy.";
        license = licenses.mpl20;
        mozPermissions = [
          "<all_urls>"
          "activeTab"
          "cookies"
          "contextMenus"
          "contextualIdentities"
          "history"
          "idle"
          "management"
          "storage"
          "unlimitedStorage"
          "tabs"
          "webRequestBlocking"
          "webRequest"
        ];
        platforms = platforms.all;
      };
    };
    "multiple-tab-handler" = buildMozillaXpiAddon {
      pname = "multiple-tab-handler";
      version = "3.2.7";
      addonId = "multipletab@piro.sakura.ne.jp";
      url = "https://addons.mozilla.org/firefox/downloads/file/5443880/multiple_tab_handler-3.2.7.xpi";
      sha256 = "6b2f7b179a7ad570725bacd4dfff9ce076bbc87a2dcbd7ee591818c72752502a";
      meta = with lib;
      {
        homepage = "http://piro.sakura.ne.jp/xul/_multipletab.html.en";
        description = "Allows you to select tabs by dragging and do something.";
        license = licenses.mpl20;
        mozPermissions = [
          "activeTab"
          "contextualIdentities"
          "cookies"
          "menus"
          "menus.overrideContext"
          "notifications"
          "storage"
          "tabs"
        ];
        platforms = platforms.all;
      };
    };
    "multiselect-for-youtube" = buildMozillaXpiAddon {
      pname = "multiselect-for-youtube";
      version = "4.0";
      addonId = "{1b84391e-7c49-4ff3-abab-07bd0a4523e4}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5106543/multiselect_for_youtube-4.0.xpi";
      sha256 = "84b59d586c5bb3c615bdc1919d5e54a157186a024d743d418664a3bc2513030d";
      meta = with lib;
      {
        homepage = "https://ms4yt.com/";
        description = "Move, sort, and copy videos in your playlists faster and easier.";
        license = licenses.mpl20;
        mozPermissions = [
          "clipboardRead"
          "storage"
          "https://www.youtube.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "musescore-downloader" = buildMozillaXpiAddon {
      pname = "musescore-downloader";
      version = "0.26.0";
      addonId = "{69856097-6e10-42e9-acc7-0c063550c7b8}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3818223/musescore_downloader-0.26.0.xpi";
      sha256 = "2d7d1d70d953231aa7464f89a33154b78019baeee855284bfe9dd2db505a8e76";
      meta = with lib;
      {
        homepage = "https://github.com/Xmader/musescore-downloader#readme";
        description = "download sheet music from musescore.com for free, no login or Musescore Pro required | 免登录、免 Musescore Pro，免费下载 musescore.com 上的曲谱";
        license = licenses.mit;
        mozPermissions = [ "*://*.musescore.com/*/*" ];
        platforms = platforms.all;
      };
    };
    "muzli" = buildMozillaXpiAddon {
      pname = "muzli";
      version = "33.2.1";
      addonId = "firefox@muz.li";
      url = "https://addons.mozilla.org/firefox/downloads/file/5370985/muzli-33.2.1.xpi";
      sha256 = "299bbd2d70e52fd660d5a5a63c07538be7f561e4241fdaf6bf515eff08b8bbde";
      meta = with lib;
      {
        homepage = "https://muz.li";
        description = "Your daily dose of design with industry news, tools, and inspiration - all in one place.";
        license = {
          shortName = "allrightsreserved";
          fullName = "All Rights Reserved";
          url = "https://en.wikipedia.org/w/index.php?title=All_rights_reserved&oldid=1101263186";
          free = false;
        };
        mozPermissions = [ "storage" "alarms" ];
        platforms = platforms.all;
      };
    };
    "native-mathml" = buildMozillaXpiAddon {
      pname = "native-mathml";
      version = "1.9.6";
      addonId = "jid1-fGtBdrROY6E1gA@jetpack";
      url = "https://addons.mozilla.org/firefox/downloads/file/4048711/native_mathml-1.9.6.xpi";
      sha256 = "fa2d2ceebd65b2e9a682dc8fcd606942f969552825c7edecaf4ef679cab06cac";
      meta = with lib;
      {
        homepage = "https://github.com/fred-wang/webextension-native-mathml";
        description = "Force MathJax/KaTeX/MediaWIki to use native MathML rendering.";
        license = licenses.mpl20;
        mozPermissions = [ "<all_urls>" ];
        platforms = platforms.all;
      };
    };
    "nekocap" = buildMozillaXpiAddon {
      pname = "nekocap";
      version = "1.25.0";
      addonId = "nekocaption@gmail.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5159569/nekocap-1.25.0.xpi";
      sha256 = "46fa390bd5d77648d2176b50002c5c09ec0c018c07fc720e5ce89d97031b0202";
      meta = with lib;
      {
        homepage = "https://nekocap.com";
        description = "Create and upload community captions for YouTube videos (and more) with this easy to use extension that supports SSA/ASS rendering.";
        license = licenses.gpl3;
        mozPermissions = [
          "storage"
          "webNavigation"
          "identity"
          "https://*.youtube.com/*"
          "https://*.tver.jp/*"
          "https://*.nicovideo.jp/*"
          "https://*.vimeo.com/*"
          "https://*.bilibili.com/*"
          "https://*.netflix.com/*"
          "https://*.primevideo.com/*"
          "https://*.twitter.com/*"
          "https://*.x.com/*"
          "https://*.wetv.vip/*"
          "https://*.tiktok.com/*"
          "https://*.iq.com/*"
          "https://*.abema.tv/*"
          "https://*.dailymotion.com/*"
          "https://*.bilibili.tv/*"
          "https://*.nogidoga.com/*"
          "https://*.cu.tbs.co.jp/*"
          "https://*.instagram.com/*"
          "https://*.unext.jp/*"
          "https://*.lemino.docomo.ne.jp/*"
          "https://*.oned.net/*"
          "https://*.archive.org/*"
        ];
        platforms = platforms.all;
      };
    };
    "new-tab-override" = buildMozillaXpiAddon {
      pname = "new-tab-override";
      version = "20.0.0";
      addonId = "newtaboverride@agenedia.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5397260/new_tab_override-20.0.0.xpi";
      sha256 = "40dc598aeddcfd595dfeaed0ed964224680d2ec2e0762ee2c8f12f832797e0fa";
      meta = with lib;
      {
        homepage = "https://www.soeren-hentzschel.at/firefox-webextensions/new-tab-override/";
        description = "New Tab Override allows you to set the page that shows whenever you open a new tab.";
        license = licenses.mpl20;
        mozPermissions = [
          "browserSettings"
          "contextualIdentities"
          "cookies"
          "history"
          "menus"
          "sessions"
          "storage"
          "tabGroups"
          "tabs"
        ];
        platforms = platforms.all;
      };
    };
    "new-window-without-toolbar" = buildMozillaXpiAddon {
      pname = "new-window-without-toolbar";
      version = "1.3.0";
      addonId = "new-window-without-toolbar@tkrkt.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/1738301/new_window_without_toolbar-1.3.0.xpi";
      sha256 = "f3504d65c0ac0fa22c37629b6767091b03802a5f15edb0f92dd1caa90a76fa91";
      meta = with lib;
      {
        description = "Open current page in new window without toolbar.";
        license = licenses.mit;
        mozPermissions = [
          "tabs"
          "contextMenus"
          "contextualIdentities"
          "cookies"
          "storage"
        ];
        platforms = platforms.all;
      };
    };
    "new-zealand-english-dict" = buildMozillaXpiAddon {
      pname = "new-zealand-english-dict";
      version = "1.0.1.3resigned1";
      addonId = "en-NZ@dictionaries.addons.mozilla.org";
      url = "https://addons.mozilla.org/firefox/downloads/file/4270296/new_zealand_english_dict-1.0.1.3resigned1.xpi";
      sha256 = "d072da080ed290c0982b28b4d51cbd384419d8f25a1e7ba69c702a74dbba389f";
      meta = with lib;
      {
        description = "New Zealand English Dictionary 1.0.1 for Firefox.";
        license = licenses.lgpl21;
        mozPermissions = [];
        platforms = platforms.all;
      };
    };
    "new_tongwentang" = buildMozillaXpiAddon {
      pname = "new_tongwentang";
      version = "2.4.0";
      addonId = "tongwen@softcup";
      url = "https://addons.mozilla.org/firefox/downloads/file/4411434/new_tongwentang-2.4.0.xpi";
      sha256 = "123a357d2d6b96c87bc044208015cca2992ce1b4fd1bd5a04ba3eefd77786e05";
      meta = with lib;
      {
        homepage = "https://github.com/softcup/New-Tongwentang-for-Firefox";
        description = "Traditional and Simplified Chinese Converter";
        license = licenses.mit;
        mozPermissions = [
          "contextMenus"
          "downloads"
          "notifications"
          "storage"
          "tabs"
          "unlimitedStorage"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "news-feed-eradicator" = buildMozillaXpiAddon {
      pname = "news-feed-eradicator";
      version = "3.1.0";
      addonId = "@news-feed-eradicator";
      url = "https://addons.mozilla.org/firefox/downloads/file/5413265/news_feed_eradicator-3.1.0.xpi";
      sha256 = "4cef83d08710cbecfc6bdcf768c4fb4e6748fb1d6201c659f0390ad94703fea3";
      meta = with lib;
      {
        homepage = "https://west.io/news-feed-eradicator";
        description = "Find yourself getting sucked in by algorithmic feeds? Eradicate distractions from popular social media sites.";
        license = licenses.mit;
        mozPermissions = [ "storage" "scripting" ];
        platforms = platforms.all;
      };
    };
    "newtab-adapter" = buildMozillaXpiAddon {
      pname = "newtab-adapter";
      version = "1.3.0";
      addonId = "newtab-adapter@gdh1995.cn";
      url = "https://addons.mozilla.org/firefox/downloads/file/3632463/newtab_adapter-1.3.0.xpi";
      sha256 = "43cee7feffb204155961be4a0f1ef441abc5e19b340c348c28c97b5cbddd86ca";
      meta = with lib;
      {
        homepage = "https://github.com/gdh1995/vimium-c-helpers/tree/master/newtab";
        description = "Take over browser's new tab settings and open another configurable URL";
        license = licenses.mit;
        mozPermissions = [];
        platforms = platforms.all;
      };
    };
    "nextcloud-passwords" = buildMozillaXpiAddon {
      pname = "nextcloud-passwords";
      version = "2.9.0";
      addonId = "ncpasswords@mdns.eu";
      url = "https://addons.mozilla.org/firefox/downloads/file/4709329/nextcloud_passwords-2.9.0.xpi";
      sha256 = "025489648447968aa828f129512710300eb1af2b19c33297d27f7d018bbef101";
      meta = with lib;
      {
        homepage = "https://github.com/marius-wieschollek/passwords-webextension";
        description = "The official browser extension for the Passwords app for Nextcloud.";
        license = licenses.lgpl3;
        mozPermissions = [
          "*://*/*"
          "tabs"
          "menus"
          "storage"
          "notifications"
          "clipboardWrite"
          "webRequest"
          "webRequestBlocking"
          "http://*/*"
          "https://*/*"
        ];
        platforms = platforms.all;
      };
    };
    "ng-inspect" = buildMozillaXpiAddon {
      pname = "ng-inspect";
      version = "1.1resigned1";
      addonId = "jid1-v6jvJrqACQCakw@jetpack";
      url = "https://addons.mozilla.org/firefox/downloads/file/4270648/ng_inspect-1.1resigned1.xpi";
      sha256 = "bbdd8f09ba7503788b687349fee8e41530bacfb29c642db1b4729b0904a780df";
      meta = with lib;
      {
        homepage = "https://github.com/christophehurpeau/ng-inspect";
        description = "Inspect the angular scope in the developper tools inspector";
        license = licenses.mit;
        mozPermissions = [ "contextMenus" "tabs" "<all_urls>" ];
        platforms = platforms.all;
      };
    };
    "nicothin-space" = buildMozillaXpiAddon {
      pname = "nicothin-space";
      version = "1.1.2";
      addonId = "{22b0eca1-8c02-4c0d-a5d7-6604ddd9836e}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4226329/nicothin_space-1.1.2.xpi";
      sha256 = "47b285c9e2612d5b3b2ac3620f7e01fd8afcf29a7bac296f8d97077830cdd972";
      meta = with lib;
      {
        homepage = "https://github.com/nicoth-in/Dark-Space-Theme";
        description = "Animated stars in dark theme.\nSeamless video background with particles moving around. Enjoy.";
        license = {
          shortName = "allrightsreserved";
          fullName = "All Rights Reserved";
          url = "https://en.wikipedia.org/w/index.php?title=All_rights_reserved&oldid=1101263186";
          free = false;
        };
        mozPermissions = [];
        platforms = platforms.all;
      };
    };
    "nighttab" = buildMozillaXpiAddon {
      pname = "nighttab";
      version = "7.3.0";
      addonId = "{47bf427e-c83d-457d-9b3d-3db4118574bd}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3848032/nighttab-7.3.0.xpi";
      sha256 = "ef53db7d9276a9f21533f8b21bc67114965c959802c0d2a92b8fce6cebed800d";
      meta = with lib;
      {
        homepage = "https://github.com/zombieFox/nightTab";
        description = "A neutral new tab page accented with a chosen colour. Customise the layout, style, background and bookmarks in nightTab.";
        license = licenses.gpl3;
        mozPermissions = [];
        platforms = platforms.all;
      };
    };
    "nitter-redirect" = buildMozillaXpiAddon {
      pname = "nitter-redirect";
      version = "1.1.5";
      addonId = "{513646f8-fb87-4135-a41e-4cf1d1ccccf2}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3614778/nitter_redirect-1.1.5.xpi";
      sha256 = "a85d0c99d4e99c7dd3907af63ce2c88653af4723f564d68a4a1b1d5bce2b995e";
      meta = with lib;
      {
        homepage = "https://github.com/SimonBrazell/nitter-redirect";
        description = "Redirects Twitter requests to Nitter, the privacy friendly alternative.";
        license = licenses.mit;
        mozPermissions = [
          "storage"
          "webRequest"
          "webRequestBlocking"
          "*://twitter.com/*"
          "*://www.twitter.com/*"
          "*://mobile.twitter.com/*"
          "*://pbs.twimg.com/*"
          "*://video.twimg.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "nixpkgs-pr-tracker" = buildMozillaXpiAddon {
      pname = "nixpkgs-pr-tracker";
      version = "0.1.6";
      addonId = "nixpkgs-pr-tracker@tahayassine.me";
      url = "https://addons.mozilla.org/firefox/downloads/file/5476417/nixpkgs_pr_tracker-0.1.6.xpi";
      sha256 = "afa442896f7af6e72c9e0790c3e4a4c13cde29f33bf8b86eb2d75334c8900f08";
      meta = with lib;
      {
        description = "Shows which branch a Nixpkgs PR is merged into.";
        license = licenses.mit;
        mozPermissions = [ "storage" "https://github.com/*" ];
        platforms = platforms.all;
      };
    };
    "no-pdf-download" = buildMozillaXpiAddon {
      pname = "no-pdf-download";
      version = "1.0.6";
      addonId = "{b9b25e4a-bdf4-4270-868c-3f619eaf437d}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3020560/no_pdf_download-1.0.6.xpi";
      sha256 = "fa27b6729178a23ccf2eee07cd7650d841fc6040f2e5adfb919931b671ed79e6";
      meta = with lib;
      {
        homepage = "https://github.com/MorbZ/no-pdf-download";
        description = "Opens all PDF files directly in the browser.";
        license = licenses.mit;
        mozPermissions = [ "webRequest" "webRequestBlocking" "<all_urls>" ];
        platforms = platforms.all;
      };
    };
    "nopow" = buildMozillaXpiAddon {
      pname = "nopow";
      version = "1.3";
      addonId = "nopow@lexi.re";
      url = "https://addons.mozilla.org/firefox/downloads/file/4559598/nopow-1.3.xpi";
      sha256 = "d41aa2df1254d4aaf1eb650d8cc624d2cc833bfecdc7cce094261af0da794ebc";
      meta = with lib;
      {
        homepage = "https://git.gay/49016/NoPoW";
        description = "Removes annoying Proof-of-Work/PoW captchas by changing the user-agent.";
        license = licenses.mit;
        mozPermissions = [ "webRequest" "webRequestBlocking" "<all_urls>" ];
        platforms = platforms.all;
      };
    };
    "nord123" = buildMozillaXpiAddon {
      pname = "nord123";
      version = "1.1";
      addonId = "{3360db90-83f8-4291-8872-377ba50fb47c}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3692469/nord123-1.1.xpi";
      sha256 = "08016b531c3c63b320f065f115bd326a56856a1c4e3cb442d4d14c998ccd7012";
      meta = with lib;
      {
        description = "A theme with the nord color scheme.";
        license = licenses.cc-by-30;
        mozPermissions = [];
        platforms = platforms.all;
      };
    };
    "norsk-bokmal-ordliste" = buildMozillaXpiAddon {
      pname = "norsk-bokmal-ordliste";
      version = "2.2.0.2resigned1";
      addonId = "nb-NO@dictionaries.addons.mozilla.org";
      url = "https://addons.mozilla.org/firefox/downloads/file/4270193/norsk_bokmal_ordliste-2.2.0.2resigned1.xpi";
      sha256 = "cacf57c358287459244ba30f7bdd524efa889bffa89c627fadbcd2af26c367a1";
      meta = with lib;
      {
        homepage = "http://firefox.no";
        description = "Norsk bokmål ordliste for Mozilla Firefox, Mozilla Thunderbird og SeaMonkey.";
        license = licenses.gpl3;
        mozPermissions = [];
        platforms = platforms.all;
      };
    };
    "nos2x-fox" = buildMozillaXpiAddon {
      pname = "nos2x-fox";
      version = "1.21.0";
      addonId = "{fdacee2c-bab4-490d-bc4b-ecdd03d5d68a}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5045061/nos2x_fox-1.21.0.xpi";
      sha256 = "6e9258b4fb845de60f5bc91b4178dfe31d972d76ce687bb44ad0234fe54ca901";
      meta = with lib;
      {
        homepage = "https://github.com/diegogurpegui/nos2x-firefox";
        description = "Nostr Signer Extension (for Firefox)";
        license = licenses.publicDomain;
        mozPermissions = [ "storage" "<all_urls>" ];
        platforms = platforms.all;
      };
    };
    "noscript" = buildMozillaXpiAddon {
      pname = "noscript";
      version = "13.6.40";
      addonId = "{73a6fe31-595d-460b-a920-fcc0f8843232}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5367052/noscript-13.6.40.xpi";
      sha256 = "3ec7ccb031f06dff971b34814dfe3a658faecc0ad3a8964cdb6dd10195f65b35";
      meta = with lib;
      {
        homepage = "https://noscript.net";
        description = "The best security you can get in a web browser! Allow potentially malicious web content to run only from sites you trust. Protect yourself against XSS other web security exploits.";
        license = licenses.gpl2;
        mozPermissions = [
          "contextMenus"
          "storage"
          "tabs"
          "unlimitedStorage"
          "scripting"
          "webNavigation"
          "webRequest"
          "webRequestBlocking"
          "webRequestFilterResponse"
          "webRequestFilterResponse.serviceWorkerScript"
          "dns"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "notifier-for-github" = buildMozillaXpiAddon {
      pname = "notifier-for-github";
      version = "24.4.24";
      addonId = "{8d1582b2-ff2a-42e0-ba40-42f4ebfe921b}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4269410/notifier_for_github-24.4.24.xpi";
      sha256 = "db67b2867fbf39a92db382e4ad77ab39ff44a7369eb6b525bff1a8995dbeb1e9";
      meta = with lib;
      {
        homepage = "https://github.com/sindresorhus/notifier-for-github";
        description = "Get notified about new GitHub notifications";
        license = licenses.mit;
        mozPermissions = [ "alarms" "storage" ];
        platforms = platforms.all;
      };
    };
    "numatrix" = buildMozillaXpiAddon {
      pname = "numatrix";
      version = "0.1.2";
      addonId = "nuMatrix@arek.codes";
      url = "https://addons.mozilla.org/firefox/downloads/file/4857563/numatrix-0.1.2.xpi";
      sha256 = "da1e86e9727ae2c3b0ce5a86a9e336ddfaf0852703dee421889b7e4bbb657225";
      meta = with lib;
      {
        homepage = "https://codeberg.org/arek/nuMatrix";
        description = "Point &amp; click to forbid/allow any class of requests made by your browser. Use it to block scripts, iframes, ads, facebook, etc. Based on uMatrix by Raymond Hill";
        license = licenses.gpl3;
        mozPermissions = [
          "browsingData"
          "cookies"
          "dns"
          "privacy"
          "storage"
          "tabs"
          "webNavigation"
          "webRequest"
          "webRequestBlocking"
          "<all_urls>"
          "http://*/*"
          "https://*/*"
        ];
        platforms = platforms.all;
      };
    };
    "nyaa-linker" = buildMozillaXpiAddon {
      pname = "nyaa-linker";
      version = "2.4.3";
      addonId = "Metacor.Code@gmail.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/4657841/nyaa_linker-2.4.3.xpi";
      sha256 = "be0abe2d4a0f8ce723adafd9e7a48bd4291bcf62d4ed47c589c8736dab43c010";
      meta = with lib;
      {
        description = "Adds a button to Anime and Manga database websites that opens a relevant Nyaa search";
        license = licenses.gpl3;
        mozPermissions = [
          "storage"
          "tabs"
          "*://*.myanimelist.net/*"
          "*://*.anilist.co/*"
          "*://*.kitsu.app/*"
          "*://*.anime-planet.com/*"
          "*://*.animenewsnetwork.com/encyclopedia/*"
          "*://*.anidb.net/*"
          "*://*.livechart.me/*"
          "*://*.mangabaka.dev/*"
          "*://*.mangabaka.org/*"
        ];
        platforms = platforms.all;
      };
    };
    "octolinker" = buildMozillaXpiAddon {
      pname = "octolinker";
      version = "6.10.5";
      addonId = "octolinker@stefanbuck.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/4029754/octolinker-6.10.5.xpi";
      sha256 = "36a953c5bd3a60648a45ec04fb131664f54f2d31caf26853c2b3d438d50674c1";
      meta = with lib;
      {
        homepage = "https://octolinker.vercel.app";
        description = "It turns language-specific module-loading statements like include, require or import into links. Depending on the language it will either redirect you to the referenced file or to an external website like a manual page or another service.";
        license = licenses.mit;
        mozPermissions = [
          "storage"
          "https://github.com/"
          "https://api.github.com/"
          "https://gist.github.com/"
          "https://octolinker-api.now.sh/"
          "https://github.com/*"
          "https://gist.github.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "octotree" = buildMozillaXpiAddon {
      pname = "octotree";
      version = "9.3.3";
      addonId = "jid1-Om7eJGwA1U8Akg@jetpack";
      url = "https://addons.mozilla.org/firefox/downloads/file/5364058/octotree-9.3.3.xpi";
      sha256 = "db7aea10f98a0d1b676eff3f8d096ae579d491f679bbe478da78634ac3480445";
      meta = with lib;
      {
        homepage = "https://github.com/buunguyen/octotree/";
        description = "GitHub on steroids";
        mozPermissions = [
          "https://api.github.com/*"
          "https://www.octotree.io/*"
          "storage"
          "contextMenus"
          "activeTab"
          "https://github.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "offline-qr-code-generator" = buildMozillaXpiAddon {
      pname = "offline-qr-code-generator";
      version = "1.9";
      addonId = "offline-qr-code@rugk.github.io";
      url = "https://addons.mozilla.org/firefox/downloads/file/4349427/offline_qr_code_generator-1.9.xpi";
      sha256 = "448c63fbd4036ed913b85a93ea57480fd7a8f8dbcaa7d8a24f99b34443a9fad1";
      meta = with lib;
      {
        homepage = "https://github.com/rugk/offline-qr-code";
        description = "This add-on allows you to quickly generate a QR code offline with the URL of the open tab or any (selected) other text! 👍\r\n\r\nIt works completely offline protecting your privacy and has a big range of features like colored QR codes!";
        license = licenses.mit;
        mozPermissions = [ "activeTab" "storage" "menus" ];
        platforms = platforms.all;
      };
    };
    "okta-browser-plugin" = buildMozillaXpiAddon {
      pname = "okta-browser-plugin";
      version = "6.49.0";
      addonId = "plugin@okta.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5103729/okta_browser_plugin-6.49.0.xpi";
      sha256 = "56d0ac99fa2428cd44459b0cb3cc8c576448aec7710279133353cf04c3c02ec1";
      meta = with lib;
      {
        homepage = "https://www.okta.com";
        description = "Okta Browser Plugin";
        license = {
          shortName = "okta";
          fullName = "Various Okta Agreements";
          url = "https://www.okta.com/agreements/";
          free = false;
        };
        mozPermissions = [
          "tabs"
          "cookies"
          "https://*/"
          "http://*/"
          "storage"
          "unlimitedStorage"
          "webRequest"
          "webRequestBlocking"
          "webNavigation"
        ];
        platforms = platforms.all;
      };
    };
    "old-reddit-redirect" = buildMozillaXpiAddon {
      pname = "old-reddit-redirect";
      version = "4.0.0";
      addonId = "{9063c2e9-e07c-4c2c-9646-cfe7ca8d0498}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5175184/old_reddit_redirect-4.0.0.xpi";
      sha256 = "17ab83dc24aa19628199233de2aed2e0960702bdd5dd34fb2fd1f7f2cd7bb100";
      meta = with lib;
      {
        homepage = "https://github.com/tom-james-watson/old-reddit-redirect";
        description = "Ensure Reddit always loads the old design";
        license = licenses.mit;
        mozPermissions = [
          "storage"
          "cookies"
          "declarativeNetRequestWithHostAccess"
          "*://*.reddit.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "omnisearch" = buildMozillaXpiAddon {
      pname = "omnisearch";
      version = "1.4.5";
      addonId = "{5bc8d6f7-79e6-42b0-a64e-06a05dc2db5d}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3925614/omnisearch-1.4.5.xpi";
      sha256 = "11b1ed044efc29ce48a2206049959700f59c33f5d631087fc83efea5b2d02696";
      meta = with lib;
      {
        homepage = "https://github.com/alyssaxuu/omni";
        description = "Supercharge Firefox with commands, shortcuts, and more";
        license = licenses.mit;
        mozPermissions = [
          "tabs"
          "activeTab"
          "bookmarks"
          "browsingData"
          "history"
          "search"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "omori-headspace-by-lemon" = buildMozillaXpiAddon {
      pname = "omori-headspace-by-lemon";
      version = "1.0";
      addonId = "{f1b7aef0-b095-4976-af76-27f6344a128e}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4069986/omori_headspace_by_lemon-1.0.xpi";
      sha256 = "1840478ad9fff5e6f31930ee7c8ffd6a84f504bac0cd30646a6919eae7ee95f3";
      meta = with lib;
      {
        description = "This theme will skin your UI to look like the Headspace sky from OMORI!";
        mozPermissions = [];
        platforms = platforms.all;
      };
    };
    "one-click-wayback" = buildMozillaXpiAddon {
      pname = "one-click-wayback";
      version = "0.2";
      addonId = "tom@tom.tf";
      url = "https://addons.mozilla.org/firefox/downloads/file/3658464/one_click_wayback-0.2.xpi";
      sha256 = "652adb4b0b1358f47fdb9ab0fd4ff9ab4cfdabde785219b7819849cbb6467e82";
      meta = with lib;
      {
        homepage = "https://git.sr.ht/~tomf/one-click-wayback";
        description = "View cached versions of your current page in the Wayback Machine.";
        license = licenses.mpl20;
        mozPermissions = [ "activeTab" ];
        platforms = platforms.all;
      };
    };
    "onepassword-password-manager" = buildMozillaXpiAddon {
      pname = "onepassword-password-manager";
      version = "8.12.51.4";
      addonId = "{d634138d-c276-4fc8-924b-40a0ea21d284}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5492900/1password_x_password_manager-8.12.51.4.xpi";
      sha256 = "4ebb03f812e265164b699a233666230035a4996da9683b5fc49d19a97647dcdc";
      meta = with lib;
      {
        homepage = "https://1password.com";
        description = "The best way to experience 1Password in your browser. Easily sign in to sites, generate passwords, and store secure information, including logins, credit cards, notes, and more.";
        license = {
          shortName = "1pwd";
          fullName = "Service Agreement for 1Password users and customers";
          url = "https://1password.com/legal/terms-of-service/";
          free = false;
        };
        mozPermissions = [
          "<all_urls>"
          "alarms"
          "clipboardWrite"
          "contextMenus"
          "downloads"
          "idle"
          "management"
          "nativeMessaging"
          "notifications"
          "privacy"
          "scripting"
          "storage"
          "tabs"
          "webNavigation"
          "webRequest"
          "webRequestBlocking"
          "declarativeNetRequestWithHostAccess"
          "https://*/*"
          "http://localhost/*"
          "https://*.1password.ca/*"
          "https://*.1password.com/*"
          "https://*.1password.eu/*"
          "https://*.b5dev.ca/*"
          "https://*.b5dev.com/*"
          "https://*.b5dev.eu/*"
          "https://*.b5local.com/*"
          "https://*.b5staging.com/*"
          "https://*.b5test.ca/*"
          "https://*.b5test.com/*"
          "https://*.b5test.eu/*"
          "https://*.b5rev.com/*"
          "https://app.kolide.com/*"
          "https://app.kolide.ca/*"
          "https://app.kolide.eu/*"
          "https://auth.kolide.com/*"
          "https://auth.kolide.ca/*"
          "https://auth.kolide.eu/*"
          "https://autofill.me/*"
          "https://portal.apono.io/*"
          "https://portal.aponodev.io/*"
        ];
        platforms = platforms.all;
      };
    };
    "onetab" = buildMozillaXpiAddon {
      pname = "onetab";
      version = "2.25";
      addonId = "extension@one-tab.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5149827/onetab-2.25.xpi";
      sha256 = "1cadebada498b074452e78e16f7964e7d4e4a01ce10721215a48fbd31df0d677";
      meta = with lib;
      {
        homepage = "https://www.one-tab.com";
        description = "Save up to 95% memory and reduce tab clutter";
        license = {
          shortName = "onetab";
          fullName = "Custom License for OneTab";
          url = "https://addons.mozilla.org/en-US/firefox/addon/onetab/license/";
          free = false;
        };
        mozPermissions = [
          "unlimitedStorage"
          "storage"
          "tabs"
          "scripting"
          "contextMenus"
        ];
        platforms = platforms.all;
      };
    };
    "open-in-browser" = buildMozillaXpiAddon {
      pname = "open-in-browser";
      version = "2.11";
      addonId = "openinbrowser@www.spasche.net";
      url = "https://addons.mozilla.org/firefox/downloads/file/3481016/open_in_browser-2.11.xpi";
      sha256 = "8abbcbfcaffd63d0501e77ae5748ec52ce4df465a83433e2063542ed74a7ce4f";
      meta = with lib;
      {
        homepage = "https://github.com/Rob--W/open-in-browser";
        description = "Offers the possibility to display documents in the browser window.";
        license = licenses.mpl20;
        mozPermissions = [
          "history"
          "menus"
          "sessions"
          "storage"
          "tabs"
          "webNavigation"
          "webRequest"
          "webRequestBlocking"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "open-in-freedium" = buildMozillaXpiAddon {
      pname = "open-in-freedium";
      version = "1.3.0";
      addonId = "freedium-browser-extension@wywywywy.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5467926/open_in_freedium-1.3.0.xpi";
      sha256 = "072bd471b99b9bb3f2ac145465946d5a2ed1ea03c4a14c312cce90e7addb7203";
      meta = with lib;
      {
        homepage = "https://github.com/wywywywy/freedium-browser-extension";
        description = "Easily open Medium articles in Freedium to bypass restrictions";
        license = licenses.mit;
        mozPermissions = [ "contextMenus" "storage" ];
        platforms = platforms.all;
      };
    };
    "open-in-vlc" = buildMozillaXpiAddon {
      pname = "open-in-vlc";
      version = "0.4.5";
      addonId = "{6b954d17-d17c-4a19-8fe6-ee8052a562d6}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4900396/open_in_vlc-0.4.5.xpi";
      sha256 = "5a87efe71376f4e75a3dda83ced9d5e1330650f2c277b5ae807c401d47bf8ed5";
      meta = with lib;
      {
        homepage = "https://webextension.org/listing/open-in-vlc.html";
        description = "Adds a context menu item to send audio/video streams directly to VLC media player";
        license = licenses.mpl20;
        mozPermissions = [
          "storage"
          "contextMenus"
          "nativeMessaging"
          "webRequest"
          "scripting"
        ];
        platforms = platforms.all;
      };
    };
    "open-url-in-container" = buildMozillaXpiAddon {
      pname = "open-url-in-container";
      version = "1.0.3";
      addonId = "{f069aec0-43c5-4bbf-b6b4-df95c4326b98}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3566167/open_url_in_container-1.0.3.xpi";
      sha256 = "687211a5fe6ee08c2b3060292858474b27f91383296bc1b6ba0391c00abc2697";
      meta = with lib;
      {
        description = "This extension enables support for opening links in specific containers using custom protocol handler. It works for terminal, OS shortcuts and regular HTML pages.";
        license = licenses.mpl20;
        mozPermissions = [ "contextualIdentities" "cookies" ];
        platforms = platforms.all;
      };
    };
    "ophirofox" = buildMozillaXpiAddon {
      pname = "ophirofox";
      version = "2.6.11215.1057";
      addonId = "{cfd3c5c2-31ec-4c1b-a28e-df38357d02d9}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5407598/ophirofox-2.6.11215.1057.xpi";
      sha256 = "31791ad722716162ed0322353396ff541e3ad6c99a83b0cdf128c788575ba5e0";
      meta = with lib;
      {
        homepage = "https://ophirofox.ophir.dev/";
        description = "Lire la presse en ligne grâce à votre compte Europresse, ou via une bibliothèque  universitaire disposant d'un partenariat avec Europresse.";
        license = licenses.mpl20;
        mozPermissions = [
          "contextMenus"
          "storage"
          "scripting"
          "webRequest"
          "webRequestBlocking"
          "https://nouveau.europresse.com/*"
          "https://eureka.cc/*"
          "https://www.lemonde.fr/*"
          "https://www.liberation.fr/*"
          "https://next.liberation.fr/*"
          "https://*.lefigaro.fr/*"
          "https://www.monde-diplomatique.fr/*"
          "https://www.courrierdesmaires.fr/*"
          "https://www.la-croix.com/*"
          "https://www.telerama.fr/*"
          "https://www.courrierinternational.com/*"
          "https://www.lamontagne.fr/*"
          "https://www.humanite.fr/*"
          "https://www.lepoint.fr/*"
          "https://www.lesoir.be/*"
          "https://www.lesechos.fr/*"
          "https://www.letemps.ch/*"
          "https://www.lalibre.be/*"
          "https://www.lavoixdunord.fr/*"
          "https://www.mediapart.fr/*"
          "https://www-mediapart-fr.bnf.idm.oclc.org/*"
          "https://www-mediapart-fr.acces-distant.bnu.fr/*"
          "https://www.ouest-france.fr/*"
          "https://www.sudouest.fr/*"
          "https://www.laprovence.com/*"
          "https://www.ladepeche.fr/*"
          "https://www.leparisien.fr/*"
          "https://lettreaudiovisuel.com/*"
          "https://www.lexpress.fr/*"
          "https://www.nouvelobs.com/*"
          "https://www.estrepublicain.fr/*"
          "https://www.latribune.fr/*"
          "https://www.lopinion.fr/*"
          "https://www.nicematin.com/*"
          "https://www.corsematin.com/*"
          "https://www.lorientlejour.com/*"
          "https://www.lavenir.net/*"
          "https://www.dhnet.be/*"
          "https://www.sudinfo.be/*"
          "https://www.letelegramme.fr/*"
          "https://www.lsa-conso.fr/*"
          "https://www.leprogres.fr/*"
          "https://www.levif.be/*"
          "https://trends.levif.be/*"
          "https://www.knack.be/*"
          "https://www.demorgen.be/*"
          "https://www.standaard.be/*"
          "https://www.ft.com/*"
          "https://www.gva.be/*"
          "https://www.nieuwsblad.be/*"
          "https://www.hln.be/*"
          "https://www.challenges.fr/*"
          "https://www.arretsurimages.net/*"
          "https://www-arretsurimages-net.bnf.idm.oclc.org/*"
          "https://www.alternatives-economiques.fr/*"
          "https://www-alternatives-economiques-fr.bnf.idm.oclc.org/*"
          "https://www.pressreader.com/*"
          "https://www.usinenouvelle.com/*"
          "https://elpais.com/*"
          "https://acteurspublics.fr/*"
          "https://www.sciencesetavenir.fr/*"
          "https://www.larecherche.fr/*"
          "https://www.larepubliquedespyrenees.fr/*"
          "https://www.journaldunet.com/*"
          "https://www.science-et-vie.com/*"
          "https://investir.lesechos.fr/*"
          "https://www.jeuneafrique.com/*"
          "https://www.leberry.fr/*"
          "https://www.economist.com/*"
          "https://www.lanouvellerepublique.fr/*"
          "https://www.lagazettedescommunes.com/*"
          "https://www.24heures.ch/*"
        ];
        platforms = platforms.all;
      };
    };
    "org-capture" = buildMozillaXpiAddon {
      pname = "org-capture";
      version = "0.2.2resigned1";
      addonId = "{ddefd400-12ea-4264-8166-481f23abaa87}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4272196/org_capture-0.2.2resigned1.xpi";
      sha256 = "eac6fdbfb90ff92862228acb7e8d265f1326ddcc4b86f87455d74ae448a22f45";
      meta = with lib;
      {
        homepage = "https://github.com/sprig/org-capture-extension";
        description = "A helper for capturing things via org-protocol in emacs: First, set up: http://orgmode.org/worg/org-contrib/org-protocol.html or https://github.com/sprig/org-capture-extension\n\nSee https://youtu.be/zKDHto-4wsU for example usage";
        license = licenses.mit;
        mozPermissions = [ "activeTab" "storage" ];
        platforms = platforms.all;
      };
    };
    "overbitewx" = buildMozillaXpiAddon {
      pname = "overbitewx";
      version = "0.4.2resigned1";
      addonId = "overbitewx@floodgap.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/4272731/overbitewx-0.4.2resigned1.xpi";
      sha256 = "130335ef18502c7bc50a3f67e91305075f1aedaf359c53c3745b46c689eb0d1a";
      meta = with lib;
      {
        description = "Re-enables the Gopher protocol in Firefox 56 and above, allowing you to enter Gopher URLs and click on Gopher links. Because WebExtensions does not yet have a TCP sockets API, this version redirects your requests to the Floodgap Public Gopher Proxy.";
        license = licenses.mpl20;
        mozPermissions = [ "tabs" ];
        platforms = platforms.all;
      };
    };
    "overview" = buildMozillaXpiAddon {
      pname = "overview";
      version = "0.5.1resigned1";
      addonId = "{2df83d0b-1ccb-47bb-81c4-1c29f5485776}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4272954/overview-0.5.1resigned1.xpi";
      sha256 = "a65032b723f1d6c94e7a8a2dab1130fc56b6daddd0a48403c1d8a60158321e36";
      meta = with lib;
      {
        homepage = "https://gitlab.petton.fr/DamienCassou/overview";
        description = "Give an overview of a page's headings in a sidebar. The sidebar has links towards each heading in the current page, making it easy to understand the structure and navigate inside the page.";
        license = licenses.mit;
        mozPermissions = [ "activeTab" "<all_urls>" ];
        platforms = platforms.all;
      };
    };
    "owasp-penetration-testing-kit" = buildMozillaXpiAddon {
      pname = "owasp-penetration-testing-kit";
      version = "10.0.0";
      addonId = "pentestkit@DenisPodgurskii";
      url = "https://addons.mozilla.org/firefox/downloads/file/5402499/owasp_penetration_testing_kit-10.0.0.xpi";
      sha256 = "5fbd0f18acaaef21d243620f9b88a19b7e5a954c903e44f52ea3c62f21d41849";
      meta = with lib;
      {
        homepage = "https://pentestkit.co.uk/";
        description = "Penetration Testing Kit is an extension for application security practitioners, penetration testers, and red teams.";
        mozPermissions = [
          "<all_urls>"
          "activeTab"
          "alarms"
          "cookies"
          "notifications"
          "storage"
          "unlimitedStorage"
          "tabs"
          "webNavigation"
          "webRequest"
          "webRequestBlocking"
          "scripting"
        ];
        platforms = platforms.all;
      };
    };
    "page-assist" = buildMozillaXpiAddon {
      pname = "page-assist";
      version = "1.5.98";
      addonId = "page-assist@nazeem";
      url = "https://addons.mozilla.org/firefox/downloads/file/5479623/page_assist-1.5.98.xpi";
      sha256 = "b97705cb4065ca1ac402f76eb530f9e1a29b95f43f75dec54cca081693d9fd43";
      meta = with lib;
      {
        homepage = "https://github.com/n4ze3m/page-assist";
        description = "Use your locally running AI models to assist you in your web browsing.";
        license = licenses.mit;
        mozPermissions = [
          "storage"
          "activeTab"
          "scripting"
          "unlimitedStorage"
          "contextMenus"
          "webRequest"
          "webRequestBlocking"
          "notifications"
          "http://*/*"
          "https://*/*"
          "file://*/*"
          "*://huggingface.co/*"
          "*://ollama.com/*"
          "*://www.youtube.com/watch*"
        ];
        platforms = platforms.all;
      };
    };
    "pakkujs" = buildMozillaXpiAddon {
      pname = "pakkujs";
      version = "2026.5.1";
      addonId = "{646d57f4-d65c-4f0d-8e80-5800b92cfdaa}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4784327/pakkujs-2026.5.1.xpi";
      sha256 = "dc1816d8bcc4531ea7c0570aaee834ea802b0fe542dd676c61736f793325b806";
      meta = with lib;
      {
        homepage = "http://s.xmcp.ltd/pakkujs/?src=amo_homepage";
        description = "瞬间过滤B站(bilibili.com)刷屏的相似弹幕，还你清爽的弹幕视频体验。\t\n*a tweak for a Chinese website. Please ignore this add-on if you are not a user of bilibili.com.*";
        license = licenses.gpl3;
        mozPermissions = [
          "notifications"
          "storage"
          "contextMenus"
          "scripting"
          "declarativeNetRequestWithHostAccess"
          "*://*.bilibili.com/*"
          "https://www.bilibili.com/robots.txt?pakku_sandbox"
        ];
        platforms = platforms.all;
      };
    };
    "paperpile" = buildMozillaXpiAddon {
      pname = "paperpile";
      version = "1.0.141";
      addonId = "firefox-production@paperpile.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5414055/paperpile_addon-1.0.141.xpi";
      sha256 = "f833cf9de4e46755dcccfd2eb8ac3c09c1310ee91919d9c47f8764f28afd77ac";
      meta = with lib;
      {
        homepage = "https://paperpile.com/?welcome";
        description = "Collect, organize, annotate and cite your research papers in Firefox.";
        license = {
          shortName = "paperpile-tos";
          fullName = "Paperpile Terms of Service";
          url = "https://paperpile.com/tos/";
          free = false;
        };
        mozPermissions = [
          "contextMenus"
          "tabs"
          "scripting"
          "<all_urls>"
          "storage"
          "unlimitedStorage"
          "declarativeNetRequestWithHostAccess"
          "cookies"
          "alarms"
          "*://app.paperpile.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "passbolt" = buildMozillaXpiAddon {
      pname = "passbolt";
      version = "5.19.0";
      addonId = "passbolt@passbolt.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5381078/passbolt-5.19.0.xpi";
      sha256 = "7e07c124ec03c8b36c0fb76590f0adf12e4206882410878d0bc93a0f652b5a9d";
      meta = with lib;
      {
        homepage = "https://www.passbolt.com";
        description = "Passbolt is an open source password manager designed for collaboration. Securely create, manage and monitor your passwords. Share them instantly with your team.";
        mozPermissions = [
          "activeTab"
          "clipboardWrite"
          "tabs"
          "storage"
          "unlimitedStorage"
          "*://*/*"
          "alarms"
          "cookies"
          "scripting"
        ];
        platforms = platforms.all;
      };
    };
    "passff" = buildMozillaXpiAddon {
      pname = "passff";
      version = "1.26";
      addonId = "passff@invicem.pro";
      url = "https://addons.mozilla.org/firefox/downloads/file/5290360/passff-1.26.xpi";
      sha256 = "2a312d69c20e5f0c1c6cb172dca4dad66fcfdff13c370d4ca0734fb5156a2be9";
      meta = with lib;
      {
        homepage = "https://codeberg.org/PassFF/passff";
        description = "Add-on that allows users of the unix password manager 'pass' to access their password store from Firefox";
        license = licenses.gpl2;
        mozPermissions = [
          "<all_urls>"
          "clipboardWrite"
          "contextMenus"
          "contextualIdentities"
          "nativeMessaging"
          "storage"
          "tabs"
          "webRequest"
          "webRequestBlocking"
        ];
        platforms = platforms.all;
      };
    };
    "pay-by-privacy" = buildMozillaXpiAddon {
      pname = "pay-by-privacy";
      version = "2.4.21";
      addonId = "privacy@privacy.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5403946/pay_by_privacy-2.4.21.xpi";
      sha256 = "70159f98d6ef587b019a10ae4104a82962ca8cc7cf6188e26adde0cf1353d14a";
      meta = with lib;
      {
        homepage = "https://privacy.com";
        description = "Privacy's Firefox add-on allows you to generate a new virtual card number with 1-click on any checkout page. Keep your payment info safe from data breaches, shady merchants, and sneaky subscription billing.";
        license = {
          shortName = "pay-by-privacy";
          fullName = "Custom License for Privacy | Protect Your Payments";
          url = "https://addons.mozilla.org/en-US/firefox/addon/pay-by-privacy/license/";
          free = false;
        };
        mozPermissions = [
          "storage"
          "tabs"
          "activeTab"
          "cookies"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "peertubeify" = buildMozillaXpiAddon {
      pname = "peertubeify";
      version = "0.6.1resigned1";
      addonId = "{01175c8e-4506-4263-bad9-d3ddfd4f5a5f}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4275922/peertubeify-0.6.1resigned1.xpi";
      sha256 = "d1752ebf0851b770be57c51e3d1dff7b61a69c12829dada885687c18d4f232b9";
      meta = with lib;
      {
        homepage = "https://gitlab.com/Ealhad/peertubeify";
        description = "PeerTubeify allows to redirect between YouTube and PeerTube and across PeerTube instances, automatically or by displaying a link.\n\nDon't forget to set your preferences :)\n\nPeerTubeify is not affiliated with PeerTube.";
        license = licenses.gpl3;
        mozPermissions = [
          "activeTab"
          "storage"
          "<all_urls>"
          "webRequest"
          "webRequestBlocking"
          "*://*.youtube.com/*"
          "*://*.invidio.us/*"
          "https://*/videos/watch/*"
        ];
        platforms = platforms.all;
      };
    };
    "persistentpin" = buildMozillaXpiAddon {
      pname = "persistentpin";
      version = "1.2.1";
      addonId = "{b8f5b973-7a28-4787-8e94-fdb7504e3991}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4737730/persistentpin-1.2.1.xpi";
      sha256 = "2260ae51c139e000bf2435b738e6df5fbf944d9da5590d51a0fe7d8e20d66474";
      meta = with lib;
      {
        homepage = "https://github.com/Faerbit/persistentpin-webextension";
        description = "Pins the same websites across browser restarts.";
        license = licenses.mit;
        mozPermissions = [ "storage" "tabs" "contextMenus" ];
        platforms = platforms.all;
      };
    };
    "pinboard" = buildMozillaXpiAddon {
      pname = "pinboard";
      version = "5.0.0";
      addonId = "{5158522f-7494-41b1-89ff-00d4cc1d87d3}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3581599/pinboard-5.0.0.xpi";
      sha256 = "767db6bcd7d4ad32478c5a38d513feeea638d1ceff231a97f40fd010a1499e59";
      meta = with lib;
      {
        homepage = "https://browsernative.com/mozilla-firefox-extensions/";
        description = "Unofficial Firefox add-on for Pinboard.in. Bookmark web pages &amp; add notes easily. Keyboard command: Alt + p";
        license = licenses.mpl20;
        mozPermissions = [ "activeTab" "menus" ];
        platforms = platforms.all;
      };
    };
    "pipewire-screenaudio" = buildMozillaXpiAddon {
      pname = "pipewire-screenaudio";
      version = "0.4.2";
      addonId = "pipewire-screenaudio@icenjim";
      url = "https://addons.mozilla.org/firefox/downloads/file/4738931/pipewire_screenaudio-0.4.2.xpi";
      sha256 = "3c9a6f2094b54ac0cadb9e1cfaf73aa1fbea332ce6f5a28d5c32c985a7363a9c";
      meta = with lib;
      {
        homepage = "https://github.com/IceDBorn/pipewire-screenaudio";
        description = "Passthrough pipewire audio to WebRTC screenshare";
        license = licenses.gpl3;
        mozPermissions = [ "nativeMessaging" "storage" "<all_urls>" ];
        platforms = platforms.all;
      };
    };
    "plasma-integration" = buildMozillaXpiAddon {
      pname = "plasma-integration";
      version = "2.2.1";
      addonId = "plasma-browser-integration@kde.org";
      url = "https://addons.mozilla.org/firefox/downloads/file/5353001/plasma_integration-2.2.1.xpi";
      sha256 = "8c2ccf51f4fb4f2db970093f6d6a6b1d99369645d01ee96f13b422eb08bb6a71";
      meta = with lib;
      {
        homepage = "http://kde.org";
        description = "Multitask efficiently by controlling browser functions from the Plasma desktop.";
        license = licenses.gpl3;
        mozPermissions = [
          "nativeMessaging"
          "notifications"
          "storage"
          "downloads"
          "tabs"
          "scripting"
          "contextMenus"
          "favicon"
          "history"
          "*://*/*"
        ];
        platforms = platforms.all;
      };
    };
    "play-to-kodi4" = buildMozillaXpiAddon {
      pname = "play-to-kodi4";
      version = "1.9.2resigned1";
      addonId = "{ba707b6e-571d-47c9-a31d-7b94807d6ee2}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4272730/play_to_kodi4-1.9.2resigned1.xpi";
      sha256 = "56c79b228994ed369231be9536e5c4bcbdc43363737d5f49f1961ea3b738e148";
      meta = with lib;
      {
        homepage = "https://github.com/maciex/play-to-kodi";
        description = "Play, queue and remote control your favourite online media on Kodi / XBMC.\n\nThis is a port of an add-on developed originally for Google Chrome.";
        license = licenses.gpl3;
        mozPermissions = [
          "storage"
          "tabs"
          "*://www.googleapis.com/*"
          "http://*/*"
          "contextMenus"
          "<all_urls>"
          "http://www.liveleak.com/view*"
          "*://*.facebook.com/*"
          "*://www.youtube.com/*"
          "*://soundcloud.com/*"
          "*://streamcloud.eu/*"
          "*://mycloudplayers.com/*"
          "*://*.khanacademy.org/*"
          "*://*.hulu.com/watch/*"
          "*://*.animelab.com/player/*"
          "*://*.lynda.com/*"
          "*://*.urgantshow.ru/page/*"
          "*://*.kino-live.org/*"
          "*://*.vessel.com/*"
          "*://*.cda.pl/*"
          "*://*.xnxx.com/*"
          "*://*.seasonvar.ru/*"
          "*://solarmoviez.to/*"
          "*://vivo.sx/*"
          "*://*.pornhub.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "playback-speed" = buildMozillaXpiAddon {
      pname = "playback-speed";
      version = "1.4.4";
      addonId = "playbackSpeed@waldemar.b";
      url = "https://addons.mozilla.org/firefox/downloads/file/3864607/playback_speed-1.4.4.xpi";
      sha256 = "49f195fe05ada13b39505f2c0aa44631e287f7d19a2242085e7725443ecc1cfd";
      meta = with lib;
      {
        homepage = "https://github.com/fx4waldi/playbackSpeed";
        description = "Control the speed of video playback.";
        license = licenses.gpl2;
        mozPermissions = [ "tabs" "activeTab" "storage" "<all_urls>" ];
        platforms = platforms.all;
      };
    };
    "polish-dictionary" = buildMozillaXpiAddon {
      pname = "polish-dictionary";
      version = "1.0.20160228.2resigned1";
      addonId = "pl@dictionaries.addons.mozilla.org";
      url = "https://addons.mozilla.org/firefox/downloads/file/4270222/polish_spellchecker_dictionary-1.0.20160228.2resigned1.xpi";
      sha256 = "bb3142c5249221856314efc1f362a33a0c315b30ff07133b33440d016e8f9972";
      meta = with lib;
      {
        homepage = "http://www.aviary.pl/";
        description = "Polish spell-check dictionary for Firefox, Thunderbird and SeaMonkey.";
        mozPermissions = [];
        platforms = platforms.all;
      };
    };
    "polkadot-js" = buildMozillaXpiAddon {
      pname = "polkadot-js";
      version = "0.64.0";
      addonId = "{7e3ce1f0-15fb-4fb1-99c6-25774749ec6d}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4930681/polkadot_js_extension-0.64.0.xpi";
      sha256 = "d678ab5a8cdf3c0123e922dea69d468f6e05e5c8f9e4bf2f580c6ed1761995b0";
      meta = with lib;
      {
        homepage = "https://github.com/polkadot-js/extension";
        description = "Manage your Polkadot accounts outside of dapps. Injects the accounts and allows signs transactions for a specific account.";
        mozPermissions = [ "storage" "tabs" "http://*/*" "https://*/*" ];
        platforms = platforms.all;
      };
    };
    "port-authority" = buildMozillaXpiAddon {
      pname = "port-authority";
      version = "2.2.0";
      addonId = "{6c00218c-707a-4977-84cf-36df1cef310f}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4516988/port_authority-2.2.0.xpi";
      sha256 = "432cde898230c6d432cf08a1ee7a605fcac8c620b8327d3f8da4f08944392731";
      meta = with lib;
      {
        homepage = "https://github.com/ACK-J/Port_Authoirty";
        description = "Blocks malicious websites from port-scanning your computer/network and dynamically blocks all LexisNexis endpoints from running their invasive data collection scripts.";
        license = licenses.gpl2;
        mozPermissions = [
          "webRequest"
          "webRequestBlocking"
          "storage"
          "tabs"
          "notifications"
          "dns"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "print-edit-we" = buildMozillaXpiAddon {
      pname = "print-edit-we";
      version = "29.7";
      addonId = "printedit-we@DW-dev";
      url = "https://addons.mozilla.org/firefox/downloads/file/4479263/print_edit_we-29.7.xpi";
      sha256 = "fadb392e13666274d09646f5ee34bf07c38a8a152a30c6afc4e23e43b0cb463a";
      meta = with lib;
      {
        description = "Edit the contents of a web page prior to printing or saving. Elements in the web page can be edited, formatted, hidden or deleted. Unwanted content, such as adverts and sidebars, can easily be removed.";
        license = licenses.gpl2;
        mozPermissions = [
          "<all_urls>"
          "tabs"
          "webNavigation"
          "webRequest"
          "webRequestBlocking"
          "contextMenus"
          "notifications"
          "storage"
        ];
        platforms = platforms.all;
      };
    };
    "print-friendly-pdf" = buildMozillaXpiAddon {
      pname = "print-friendly-pdf";
      version = "7.17.0";
      addonId = "jid0-YQz0l1jthOIz179ehuitYAOdBEs@jetpack";
      url = "https://addons.mozilla.org/firefox/downloads/file/5500640/print_friendly_pdf-7.17.0.xpi";
      sha256 = "814c9a62e6f1e28fadd61565c7bc2ed468eb6ef26e530512d690927786744249";
      meta = with lib;
      {
        homepage = "https://www.printfriendly.com/";
        description = "Make web pages printer-friendly, convert to PDFs, or capture full page screenshots. Remove ads for clean pages ready to print or save as PDFs.";
        license = {
          shortName = "print-friendly-pdf";
          fullName = "Custom License for Print Friendly & PDF";
          url = "https://addons.mozilla.org/en-US/firefox/addon/print-friendly-pdf/license/";
          free = false;
        };
        mozPermissions = [
          "activeTab"
          "contextMenus"
          "scripting"
          "storage"
          "unlimitedStorage"
        ];
        platforms = platforms.all;
      };
    };
    "print-to-pdf-document" = buildMozillaXpiAddon {
      pname = "print-to-pdf-document";
      version = "0.1.1";
      addonId = "{9ab38051-cd73-4e46-b7bd-dc147f6f6b29}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3985408/print_to_pdf_document-0.1.1.xpi";
      sha256 = "d4d37118865ae9a2c6dd38b4898b8ca65a49894833935b7194713cc478e78dd4";
      meta = with lib;
      {
        homepage = "https://mybrowseraddon.com/print-to-pdf.html";
        description = "Easily print any page to PDF with just one click!";
        license = licenses.mpl20;
        mozPermissions = [ "tabs" "storage" "<all_urls>" "contextMenus" ];
        platforms = platforms.all;
      };
    };
    "privacy-badger" = buildMozillaXpiAddon {
      pname = "privacy-badger";
      version = "2026.9.15";
      addonId = "jid1-MnnxcxisBPnSXQ@jetpack";
      url = "https://addons.mozilla.org/firefox/downloads/file/5032646/privacy_badger17-2026.9.15.xpi";
      sha256 = "97cd8911e3486da34a532a7c7f2806cd6d0cfa117a1fbe5e8747042a94442d62";
      meta = with lib;
      {
        homepage = "https://privacybadger.org/";
        description = "You need more than an ad blocker. Stop companies from spying on you with an extension developed by member-supported digital rights nonprofit EFF.";
        license = licenses.gpl3;
        mozPermissions = [
          "<all_urls>"
          "alarms"
          "privacy"
          "scripting"
          "storage"
          "tabs"
          "webNavigation"
          "webRequest"
          "webRequestBlocking"
          "https://*.facebook.com/*"
          "http://*.facebook.com/*"
          "https://*.messenger.com/*"
          "http://*.messenger.com/*"
          "*://*.facebookcorewwwi.onion/*"
          "https://docs.google.com/*"
          "http://docs.google.com/*"
          "https://mail.google.com/*"
          "http://mail.google.com/*"
          "https://www.google.com/*"
          "http://www.google.com/*"
          "https://www.google.ad/*"
          "http://www.google.ad/*"
          "https://www.google.ae/*"
          "http://www.google.ae/*"
          "https://www.google.com.af/*"
          "http://www.google.com.af/*"
          "https://www.google.com.ag/*"
          "http://www.google.com.ag/*"
          "https://www.google.com.ai/*"
          "http://www.google.com.ai/*"
          "https://www.google.al/*"
          "http://www.google.al/*"
          "https://www.google.am/*"
          "http://www.google.am/*"
          "https://www.google.co.ao/*"
          "http://www.google.co.ao/*"
          "https://www.google.com.ar/*"
          "http://www.google.com.ar/*"
          "https://www.google.as/*"
          "http://www.google.as/*"
          "https://www.google.at/*"
          "http://www.google.at/*"
          "https://www.google.com.au/*"
          "http://www.google.com.au/*"
          "https://www.google.az/*"
          "http://www.google.az/*"
          "https://www.google.ba/*"
          "http://www.google.ba/*"
          "https://www.google.com.bd/*"
          "http://www.google.com.bd/*"
          "https://www.google.be/*"
          "http://www.google.be/*"
          "https://www.google.bf/*"
          "http://www.google.bf/*"
          "https://www.google.bg/*"
          "http://www.google.bg/*"
          "https://www.google.com.bh/*"
          "http://www.google.com.bh/*"
          "https://www.google.bi/*"
          "http://www.google.bi/*"
          "https://www.google.bj/*"
          "http://www.google.bj/*"
          "https://www.google.com.bn/*"
          "http://www.google.com.bn/*"
          "https://www.google.com.bo/*"
          "http://www.google.com.bo/*"
          "https://www.google.com.br/*"
          "http://www.google.com.br/*"
          "https://www.google.bs/*"
          "http://www.google.bs/*"
          "https://www.google.bt/*"
          "http://www.google.bt/*"
          "https://www.google.co.bw/*"
          "http://www.google.co.bw/*"
          "https://www.google.by/*"
          "http://www.google.by/*"
          "https://www.google.com.bz/*"
          "http://www.google.com.bz/*"
          "https://www.google.ca/*"
          "http://www.google.ca/*"
          "https://www.google.cd/*"
          "http://www.google.cd/*"
          "https://www.google.cf/*"
          "http://www.google.cf/*"
          "https://www.google.cg/*"
          "http://www.google.cg/*"
          "https://www.google.ch/*"
          "http://www.google.ch/*"
          "https://www.google.ci/*"
          "http://www.google.ci/*"
          "https://www.google.co.ck/*"
          "http://www.google.co.ck/*"
          "https://www.google.cl/*"
          "http://www.google.cl/*"
          "https://www.google.cm/*"
          "http://www.google.cm/*"
          "https://www.google.cn/*"
          "http://www.google.cn/*"
          "https://www.google.com.co/*"
          "http://www.google.com.co/*"
          "https://www.google.co.cr/*"
          "http://www.google.co.cr/*"
          "https://www.google.com.cu/*"
          "http://www.google.com.cu/*"
          "https://www.google.cv/*"
          "http://www.google.cv/*"
          "https://www.google.com.cy/*"
          "http://www.google.com.cy/*"
          "https://www.google.cz/*"
          "http://www.google.cz/*"
          "https://www.google.de/*"
          "http://www.google.de/*"
          "https://www.google.dj/*"
          "http://www.google.dj/*"
          "https://www.google.dk/*"
          "http://www.google.dk/*"
          "https://www.google.dm/*"
          "http://www.google.dm/*"
          "https://www.google.com.do/*"
          "http://www.google.com.do/*"
          "https://www.google.dz/*"
          "http://www.google.dz/*"
          "https://www.google.com.ec/*"
          "http://www.google.com.ec/*"
          "https://www.google.ee/*"
          "http://www.google.ee/*"
          "https://www.google.com.eg/*"
          "http://www.google.com.eg/*"
          "https://www.google.es/*"
          "http://www.google.es/*"
          "https://www.google.com.et/*"
          "http://www.google.com.et/*"
          "https://www.google.fi/*"
          "http://www.google.fi/*"
          "https://www.google.com.fj/*"
          "http://www.google.com.fj/*"
          "https://www.google.fm/*"
          "http://www.google.fm/*"
          "https://www.google.fr/*"
          "http://www.google.fr/*"
          "https://www.google.ga/*"
          "http://www.google.ga/*"
          "https://www.google.ge/*"
          "http://www.google.ge/*"
          "https://www.google.gg/*"
          "http://www.google.gg/*"
          "https://www.google.com.gh/*"
          "http://www.google.com.gh/*"
          "https://www.google.com.gi/*"
          "http://www.google.com.gi/*"
          "https://www.google.gl/*"
          "http://www.google.gl/*"
          "https://www.google.gm/*"
          "http://www.google.gm/*"
          "https://www.google.gr/*"
          "http://www.google.gr/*"
          "https://www.google.com.gt/*"
          "http://www.google.com.gt/*"
          "https://www.google.gy/*"
          "http://www.google.gy/*"
          "https://www.google.com.hk/*"
          "http://www.google.com.hk/*"
          "https://www.google.hn/*"
          "http://www.google.hn/*"
          "https://www.google.hr/*"
          "http://www.google.hr/*"
          "https://www.google.ht/*"
          "http://www.google.ht/*"
          "https://www.google.hu/*"
          "http://www.google.hu/*"
          "https://www.google.co.id/*"
          "http://www.google.co.id/*"
          "https://www.google.ie/*"
          "http://www.google.ie/*"
          "https://www.google.co.il/*"
          "http://www.google.co.il/*"
          "https://www.google.im/*"
          "http://www.google.im/*"
          "https://www.google.co.in/*"
          "http://www.google.co.in/*"
          "https://www.google.iq/*"
          "http://www.google.iq/*"
          "https://www.google.is/*"
          "http://www.google.is/*"
          "https://www.google.it/*"
          "http://www.google.it/*"
          "https://www.google.je/*"
          "http://www.google.je/*"
          "https://www.google.com.jm/*"
          "http://www.google.com.jm/*"
          "https://www.google.jo/*"
          "http://www.google.jo/*"
          "https://www.google.co.jp/*"
          "http://www.google.co.jp/*"
          "https://www.google.co.ke/*"
          "http://www.google.co.ke/*"
          "https://www.google.com.kh/*"
          "http://www.google.com.kh/*"
          "https://www.google.ki/*"
          "http://www.google.ki/*"
          "https://www.google.kg/*"
          "http://www.google.kg/*"
          "https://www.google.co.kr/*"
          "http://www.google.co.kr/*"
          "https://www.google.com.kw/*"
          "http://www.google.com.kw/*"
          "https://www.google.kz/*"
          "http://www.google.kz/*"
          "https://www.google.la/*"
          "http://www.google.la/*"
          "https://www.google.com.lb/*"
          "http://www.google.com.lb/*"
          "https://www.google.li/*"
          "http://www.google.li/*"
          "https://www.google.lk/*"
          "http://www.google.lk/*"
          "https://www.google.co.ls/*"
          "http://www.google.co.ls/*"
          "https://www.google.lt/*"
          "http://www.google.lt/*"
          "https://www.google.lu/*"
          "http://www.google.lu/*"
          "https://www.google.lv/*"
          "http://www.google.lv/*"
          "https://www.google.com.ly/*"
          "http://www.google.com.ly/*"
          "https://www.google.co.ma/*"
          "http://www.google.co.ma/*"
          "https://www.google.md/*"
          "http://www.google.md/*"
          "https://www.google.me/*"
          "http://www.google.me/*"
          "https://www.google.mg/*"
          "http://www.google.mg/*"
          "https://www.google.mk/*"
          "http://www.google.mk/*"
          "https://www.google.ml/*"
          "http://www.google.ml/*"
          "https://www.google.com.mm/*"
          "http://www.google.com.mm/*"
          "https://www.google.mn/*"
          "http://www.google.mn/*"
          "https://www.google.ms/*"
          "http://www.google.ms/*"
          "https://www.google.com.mt/*"
          "http://www.google.com.mt/*"
          "https://www.google.mu/*"
          "http://www.google.mu/*"
          "https://www.google.mv/*"
          "http://www.google.mv/*"
          "https://www.google.mw/*"
          "http://www.google.mw/*"
          "https://www.google.com.mx/*"
          "http://www.google.com.mx/*"
          "https://www.google.com.my/*"
          "http://www.google.com.my/*"
          "https://www.google.co.mz/*"
          "http://www.google.co.mz/*"
          "https://www.google.com.na/*"
          "http://www.google.com.na/*"
          "https://www.google.com.ng/*"
          "http://www.google.com.ng/*"
          "https://www.google.com.ni/*"
          "http://www.google.com.ni/*"
          "https://www.google.ne/*"
          "http://www.google.ne/*"
          "https://www.google.nl/*"
          "http://www.google.nl/*"
          "https://www.google.no/*"
          "http://www.google.no/*"
          "https://www.google.com.np/*"
          "http://www.google.com.np/*"
          "https://www.google.nr/*"
          "http://www.google.nr/*"
          "https://www.google.nu/*"
          "http://www.google.nu/*"
          "https://www.google.co.nz/*"
          "http://www.google.co.nz/*"
          "https://www.google.com.om/*"
          "http://www.google.com.om/*"
          "https://www.google.com.pa/*"
          "http://www.google.com.pa/*"
          "https://www.google.com.pe/*"
          "http://www.google.com.pe/*"
          "https://www.google.com.pg/*"
          "http://www.google.com.pg/*"
          "https://www.google.com.ph/*"
          "http://www.google.com.ph/*"
          "https://www.google.com.pk/*"
          "http://www.google.com.pk/*"
          "https://www.google.pl/*"
          "http://www.google.pl/*"
          "https://www.google.pn/*"
          "http://www.google.pn/*"
          "https://www.google.com.pr/*"
          "http://www.google.com.pr/*"
          "https://www.google.ps/*"
          "http://www.google.ps/*"
          "https://www.google.pt/*"
          "http://www.google.pt/*"
          "https://www.google.com.py/*"
          "http://www.google.com.py/*"
          "https://www.google.com.qa/*"
          "http://www.google.com.qa/*"
          "https://www.google.ro/*"
          "http://www.google.ro/*"
          "https://www.google.ru/*"
          "http://www.google.ru/*"
          "https://www.google.rw/*"
          "http://www.google.rw/*"
          "https://www.google.com.sa/*"
          "http://www.google.com.sa/*"
          "https://www.google.com.sb/*"
          "http://www.google.com.sb/*"
          "https://www.google.sc/*"
          "http://www.google.sc/*"
          "https://www.google.se/*"
          "http://www.google.se/*"
          "https://www.google.com.sg/*"
          "http://www.google.com.sg/*"
          "https://www.google.sh/*"
          "http://www.google.sh/*"
          "https://www.google.si/*"
          "http://www.google.si/*"
          "https://www.google.sk/*"
          "http://www.google.sk/*"
          "https://www.google.com.sl/*"
          "http://www.google.com.sl/*"
          "https://www.google.sn/*"
          "http://www.google.sn/*"
          "https://www.google.so/*"
          "http://www.google.so/*"
          "https://www.google.sm/*"
          "http://www.google.sm/*"
          "https://www.google.sr/*"
          "http://www.google.sr/*"
          "https://www.google.st/*"
          "http://www.google.st/*"
          "https://www.google.com.sv/*"
          "http://www.google.com.sv/*"
          "https://www.google.td/*"
          "http://www.google.td/*"
          "https://www.google.tg/*"
          "http://www.google.tg/*"
          "https://www.google.co.th/*"
          "http://www.google.co.th/*"
          "https://www.google.com.tj/*"
          "http://www.google.com.tj/*"
          "https://www.google.tl/*"
          "http://www.google.tl/*"
          "https://www.google.tm/*"
          "http://www.google.tm/*"
          "https://www.google.tn/*"
          "http://www.google.tn/*"
          "https://www.google.to/*"
          "http://www.google.to/*"
          "https://www.google.com.tr/*"
          "http://www.google.com.tr/*"
          "https://www.google.tt/*"
          "http://www.google.tt/*"
          "https://www.google.com.tw/*"
          "http://www.google.com.tw/*"
          "https://www.google.co.tz/*"
          "http://www.google.co.tz/*"
          "https://www.google.com.ua/*"
          "http://www.google.com.ua/*"
          "https://www.google.co.ug/*"
          "http://www.google.co.ug/*"
          "https://www.google.co.uk/*"
          "http://www.google.co.uk/*"
          "https://www.google.com.uy/*"
          "http://www.google.com.uy/*"
          "https://www.google.co.uz/*"
          "http://www.google.co.uz/*"
          "https://www.google.com.vc/*"
          "http://www.google.com.vc/*"
          "https://www.google.co.ve/*"
          "http://www.google.co.ve/*"
          "https://www.google.vg/*"
          "http://www.google.vg/*"
          "https://www.google.co.vi/*"
          "http://www.google.co.vi/*"
          "https://www.google.com.vn/*"
          "http://www.google.com.vn/*"
          "https://www.google.vu/*"
          "http://www.google.vu/*"
          "https://www.google.ws/*"
          "http://www.google.ws/*"
          "https://www.google.rs/*"
          "http://www.google.rs/*"
          "https://www.google.co.za/*"
          "http://www.google.co.za/*"
          "https://www.google.co.zm/*"
          "http://www.google.co.zm/*"
          "https://www.google.co.zw/*"
          "http://www.google.co.zw/*"
          "https://www.google.cat/*"
          "http://www.google.cat/*"
        ];
        platforms = platforms.all;
      };
    };
    "privacy-pass" = buildMozillaXpiAddon {
      pname = "privacy-pass";
      version = "4.0.2";
      addonId = "{48748554-4c01-49e8-94af-79662bf34d50}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4258867/privacy_pass-4.0.2.xpi";
      sha256 = "48e832600bdd47639d17ed2a99ea74d2eb1e12728e8b743a7057420b7f72102f";
      meta = with lib;
      {
        homepage = "https://github.com/cloudflare/pp-browser-extension";
        description = "Client support for Privacy Pass anonymous authorization protocol.";
        license = licenses.bsd2;
        mozPermissions = [
          "<all_urls>"
          "storage"
          "tabs"
          "webRequest"
          "webRequestBlocking"
        ];
        platforms = platforms.all;
      };
    };
    "privacy-possum" = buildMozillaXpiAddon {
      pname = "privacy-possum";
      version = "2019.7.18";
      addonId = "woop-NoopscooPsnSXQ@jetpack";
      url = "https://addons.mozilla.org/firefox/downloads/file/3360398/privacy_possum-2019.7.18.xpi";
      sha256 = "0840a8c443e25d8a65da22ce1b557216456b900a699b3541e42e1b47e8cb6c0e";
      meta = with lib;
      {
        homepage = "https://github.com/cowlicks/privacypossum";
        description = "Privacy Possum monkey wrenches common commercial tracking methods by reducing and falsifying the data gathered by tracking companies.";
        license = licenses.gpl3;
        mozPermissions = [
          "tabs"
          "http://*/*"
          "https://*/*"
          "contextMenus"
          "webRequest"
          "webRequestBlocking"
          "webNavigation"
          "storage"
          "cookies"
          "*://twitter.com/*"
          "*://tweetdeck.twitter.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "privacy-redirect" = buildMozillaXpiAddon {
      pname = "privacy-redirect";
      version = "1.1.49";
      addonId = "{b7f9d2cd-d772-4302-8c3f-eb941af36f76}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3815058/privacy_redirect-1.1.49.xpi";
      sha256 = "9f1cf6e58fa3f86d180b5b99549fa666fa853a827c48cb231558566b0c1c3c75";
      meta = with lib;
      {
        homepage = "https://github.com/SimonBrazell/privacy-redirect";
        description = "Redirects Twitter, YouTube, Instagram and more to privacy friendly alternatives.";
        license = licenses.gpl3Plus;
        mozPermissions = [
          "storage"
          "webRequest"
          "webRequestBlocking"
          "<all_urls>"
          "*://twitter.com/*"
          "*://www.twitter.com/*"
          "*://mobile.twitter.com/*"
          "*://pbs.twimg.com/*"
          "*://video.twimg.com/*"
          "*://invidious.snopyta.org/*"
          "*://invidious.xyz/*"
          "*://invidious.kavin.rocks/*"
          "*://tube.connect.cafe/*"
          "*://invidious.zapashcanon.fr/*"
          "*://invidiou.site/*"
          "*://vid.mint.lgbt/*"
          "*://invidious.site/*"
          "*://yewtu.be/*"
          "*://invidious.tube/*"
          "*://invidious.silkky.cloud/*"
          "*://invidious.himiko.cloud/*"
          "*://inv.skyn3t.in/*"
          "*://tube.incognet.io/*"
          "*://invidious.tinfoil-hat.net/*"
          "*://invidious.namazso.eu/*"
          "*://vid.puffyan.us/*"
          "*://dev.viewtube.io/*"
          "*://invidious.048596.xyz/*"
          "*://fz253lmuao3strwbfbmx46yu7acac2jz27iwtorgmbqlkurlclmancad.onion/*"
          "*://qklhadlycap4cnod.onion/*"
          "*://c7hqkpkpemu6e7emz5b4vyz7idjgdvgaaa3dyimmeojqbgpea3xqjoid.onion/*"
          "*://w6ijuptxiku4xpnnaetxvnkc5vqcdu7mgns2u77qefoixi63vbvnpnqd.onion/*"
        ];
        platforms = platforms.all;
      };
    };
    "privacy-settings" = buildMozillaXpiAddon {
      pname = "privacy-settings";
      version = "0.4.1";
      addonId = "jid1-CKHySAadH4nL6Q@jetpack";
      url = "https://addons.mozilla.org/firefox/downloads/file/4990998/privacy_settings-0.4.1.xpi";
      sha256 = "1f62265d1413e49d5c2abdd8b96d35468ce95fa427688456acaeff3180646b87";
      meta = with lib;
      {
        homepage = "http://add0n.com/privacy-settings.html";
        description = "Alter Firefox's built-in privacy settings easily with a toolbar panel.";
        license = licenses.mpl20;
        mozPermissions = [ "privacy" "storage" "contextMenus" ];
        platforms = platforms.all;
      };
    };
    "private-grammar-checker-harper" = buildMozillaXpiAddon {
      pname = "private-grammar-checker-harper";
      version = "3.5.0";
      addonId = "harper@writewithharper.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5499027/private_grammar_checker_harper-3.5.0.xpi";
      sha256 = "8d0cc63cf4df7ff0a0891a1c40a8626807d6eab0dea68c7553680ba0d5c61fca";
      meta = with lib;
      {
        homepage = "https://writewithharper.com";
        description = "A private grammar checker for 21st Century English";
        license = licenses.asl20;
        mozPermissions = [
          "storage"
          "tabs"
          "https://docs.google.com/document/*"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "private-relay" = buildMozillaXpiAddon {
      pname = "private-relay";
      version = "2.8.1";
      addonId = "private-relay@firefox.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/4205650/private_relay-2.8.1.xpi";
      sha256 = "4a85ddc1cd19d2a156c4efe76225d424c0c32e700ab77601f8c1e50d7975cd9d";
      meta = with lib;
      {
        homepage = "https://relay.firefox.com/";
        description = "Firefox Relay lets you generate email aliases that forward to your real inbox. Use it to hide your real email address and protect yourself from hackers and unwanted mail.";
        license = licenses.mpl20;
        mozPermissions = [
          "<all_urls>"
          "storage"
          "menus"
          "contextMenus"
          "https://relay.firefox.com/"
          "https://relay.firefox.com/**"
          "https://relay.firefox.com/accounts/profile/**"
          "https://relay.firefox.com/accounts/settings/**"
        ];
        platforms = platforms.all;
      };
    };
    "prometheus-formatter" = buildMozillaXpiAddon {
      pname = "prometheus-formatter";
      version = "3.2.1";
      addonId = "prometheus-formatter@frederic-hemberger.de";
      url = "https://addons.mozilla.org/firefox/downloads/file/4657124/prometheus_formatter-3.2.1.xpi";
      sha256 = "6b4f66f62a985dc16160ef311cdc7c13b7b23b1fc025350e48c281946234dc04";
      meta = with lib;
      {
        homepage = "https://github.com/fhemberger/prometheus-formatter";
        description = "Makes plain Prometheus/OpenMetrics endpoints easier to read.";
        license = licenses.mit;
        mozPermissions = [ "storage" "http://*/*" "https://*/*" ];
        platforms = platforms.all;
      };
    };
    "promnesia" = buildMozillaXpiAddon {
      pname = "promnesia";
      version = "1.4.2";
      addonId = "{07c6b8e1-94f7-4bbf-8e91-26c0a8992ab5}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4756274/promnesia-1.4.2.xpi";
      sha256 = "2139e9e391275a0115803ec46a33e0929c55a32ce9d57b5c8ff2d39718659bfe";
      meta = with lib;
      {
        homepage = "https://github.com/karlicoss/promnesia";
        description = "Recall which pages you already visited, why and in which context";
        license = licenses.mit;
        mozPermissions = [
          "storage"
          "webNavigation"
          "contextMenus"
          "notifications"
          "bookmarks"
          "history"
          "scripting"
        ];
        platforms = platforms.all;
      };
    };
    "pronoundb" = buildMozillaXpiAddon {
      pname = "pronoundb";
      version = "0.14.6";
      addonId = "firefox-addon@pronoundb.org";
      url = "https://addons.mozilla.org/firefox/downloads/file/4376744/pronoundb-0.14.6.xpi";
      sha256 = "5fb1f32c2584e90a1fc8ae5c5471584fa0d4ec0e6af80c6a2d1be8fe64c4ad00";
      meta = with lib;
      {
        homepage = "https://pronoundb.org";
        description = "PronounDB is a browser extension that helps people know each other's pronouns easily and instantly. Whether hanging out on a Twitch chat, or on any of the supported platforms, PronounDB will make your life easier.";
        license = licenses.bsd2;
        mozPermissions = [
          "activeTab"
          "storage"
          "https://*.pronoundb.org/*"
          "https://*.discord.com/*"
          "https://*.github.com/*"
          "https://*.modrinth.com/*"
          "https://*.twitch.tv/*"
          "https://*.twitter.com/*"
          "https://*.x.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "proton-pass" = buildMozillaXpiAddon {
      pname = "proton-pass";
      version = "1.46.0";
      addonId = "78272b6fa58f4a1abaac99321d503a20@proton.me";
      url = "https://addons.mozilla.org/firefox/downloads/file/5426167/proton_pass-1.46.0.xpi";
      sha256 = "7fa431629d8ca37227179f692ec9f9208943ae1eace29ca90f1075d8f0aeb409";
      meta = with lib;
      {
        homepage = "https://proton.me";
        description = "Free and unlimited password manager to keep your login credentials safe and manage them directly in your browser.";
        license = licenses.gpl3;
        mozPermissions = [
          "activeTab"
          "alarms"
          "scripting"
          "storage"
          "unlimitedStorage"
          "webNavigation"
          "webRequest"
          "webRequestBlocking"
          "https://*/*"
          "http://*/*"
          "https://account.proton.me/*"
          "https://pass.proton.me/*"
        ];
        platforms = platforms.all;
      };
    };
    "proton-vpn" = buildMozillaXpiAddon {
      pname = "proton-vpn";
      version = "1.3.17";
      addonId = "vpn@proton.ch";
      url = "https://addons.mozilla.org/firefox/downloads/file/5422965/proton_vpn_firefox_extension-1.3.17.xpi";
      sha256 = "81461f835738e94c2c4e8baf916486f6ced197d16150b18a61a11c23e9f8d7f1";
      meta = with lib;
      {
        homepage = "https://protonvpn.com/";
        description = "Secure your internet and protect your online privacy in one click.";
        license = licenses.gpl3;
        mozPermissions = [
          "declarativeNetRequestWithHostAccess"
          "idle"
          "notifications"
          "privacy"
          "scripting"
          "storage"
          "unlimitedStorage"
          "tabs"
          "webRequest"
          "activeTab"
          "webRequestBlocking"
          "https://account.protonvpn.com/*"
          "https://account.proton.me/*"
        ];
        platforms = platforms.all;
      };
    };
    "protondb-for-steam" = buildMozillaXpiAddon {
      pname = "protondb-for-steam";
      version = "2.3.1";
      addonId = "{30280527-c46c-4e03-bb16-2e3ed94fa57c}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5021069/protondb_for_steam-2.3.1.xpi";
      sha256 = "9b31b0ea189b909fe52513e91f210d45b366817a966c9512784fbbd97bec7acc";
      meta = with lib;
      {
        homepage = "https://github.com/tryton-vanmeer/ProtonDB-for-Steam#protondb-for-steam";
        description = "Shows ratings from protondb.com on Steam";
        license = licenses.lgpl3;
        mozPermissions = [
          "https://www.protondb.com/*"
          "https://store.steampowered.com/app/*"
          "https://store.steampowered.com/wishlist/*"
          "https://steamcommunity.com/id/*/games"
          "https://steamcommunity.com/id/*/games?tab=*"
        ];
        platforms = platforms.all;
      };
    };
    "protoots" = buildMozillaXpiAddon {
      pname = "protoots";
      version = "1.2.3";
      addonId = "protoots@trans.rights";
      url = "https://addons.mozilla.org/firefox/downloads/file/4291719/protoots-1.2.3.xpi";
      sha256 = "c0e1fe1e08d38f253a7144d178a17d3dd9e4ea75ce3164cfa99b3193626c8912";
      meta = with lib;
      {
        homepage = "https://github.com/ItsVipra/ProToots";
        description = "puts pronouns next to usernames on mastodon";
        license = licenses.osl3;
        mozPermissions = [
          "storage"
          "https://en.pronouns.page/api/*"
          "*://*/*"
        ];
        platforms = platforms.all;
      };
    };
    "purple-private-windows" = buildMozillaXpiAddon {
      pname = "purple-private-windows";
      version = "1.1";
      addonId = "purplePrivateWindows@waldemar.b";
      url = "https://addons.mozilla.org/firefox/downloads/file/3423600/purple_private_windows-1.1.xpi";
      sha256 = "14cbb9b58ecfc0f4e9533ae76cada281f2614822946f538c48f2218c80702e89";
      meta = with lib;
      {
        description = "Private windows are now purple.\n\nWhen you open a new private window, the appearance of the other windows changes, so in the extension settings, select the theme you are using.";
        license = licenses.gpl2;
        mozPermissions = [ "theme" "storage" ];
        platforms = platforms.all;
      };
    };
    "purpleadblock" = buildMozillaXpiAddon {
      pname = "purpleadblock";
      version = "2.11.1";
      addonId = "{a7399979-5203-4489-9861-b168187b52e1}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5486314/purpleadblock-2.11.1.xpi";
      sha256 = "7bb05da9b6e6742e36d9c83719016af292906b9a33aa7def97a1ccc2de7d4446";
      meta = with lib;
      {
        description = "Blocks the ads Twitch puts in live streams by editing the stream playlists inside the Twitch player. No proxy, no data collected.";
        mozPermissions = [ "https://*.twitch.tv/*" "activeTab" "storage" ];
        platforms = platforms.all;
      };
    };
    "pushbullet" = buildMozillaXpiAddon {
      pname = "pushbullet";
      version = "366";
      addonId = "jid1-BYcQOfYfmBMd9A@jetpack";
      url = "https://addons.mozilla.org/firefox/downloads/file/4088745/pushbullet-366.xpi";
      sha256 = "556d3b42a71ac1c032cbcd0c91106a5773fbd07fb65a3362a908a89823cad96f";
      meta = with lib;
      {
        homepage = "https://www.pushbullet.com";
        description = "Pushbullet enables you to see your calls and texts on your computer and easily send links and files from your computer to phone.";
        license = licenses.mpl20;
        mozPermissions = [
          "activeTab"
          "contextMenus"
          "cookies"
          "notifications"
          "idle"
          "https://*.pushbullet.com/*"
          "http://*.pushbullet.com/*"
          "http://localhost:20807/*"
        ];
        platforms = platforms.all;
      };
    };
    "pwas-for-firefox" = buildMozillaXpiAddon {
      pname = "pwas-for-firefox";
      version = "2.21.0";
      addonId = "firefoxpwa@filips.si";
      url = "https://addons.mozilla.org/firefox/downloads/file/5362488/pwas_for_firefox-2.21.0.xpi";
      sha256 = "261161ac2d5100c3edaca36450dbf31af91c9cc67aef6853d7b9237104f0e55c";
      meta = with lib;
      {
        homepage = "https://github.com/filips123/PWAsForFirefox";
        description = "A tool to install, manage and use Progressive Web Apps (PWAs) in Mozilla Firefox";
        license = licenses.mpl20;
        mozPermissions = [
          "http://*/*"
          "https://*/*"
          "nativeMessaging"
          "notifications"
          "storage"
        ];
        platforms = platforms.all;
      };
    };
    "pwnfox" = buildMozillaXpiAddon {
      pname = "pwnfox";
      version = "1.0.4";
      addonId = "PwnFox@bi.tk";
      url = "https://addons.mozilla.org/firefox/downloads/file/3996527/pwnfox-1.0.4.xpi";
      sha256 = "a4771718dba038132d00c8a4f472eb777a9720af68faf65aa0579ee67cbb64cc";
      meta = with lib;
      {
        homepage = "https://github.com/B-i-t-K/PwnFox";
        description = "PwnFox is a Firefox/Burp extension that provide usefull tools for your security audit.";
        license = licenses.mit;
        mozPermissions = [
          "activeTab"
          "storage"
          "webRequest"
          "contextualIdentities"
          "cookies"
          "proxy"
          "theme"
          "webRequestBlocking"
          "<all_urls>"
          "tabs"
          "devtools"
        ];
        platforms = platforms.all;
      };
    };
    "pystol" = buildMozillaXpiAddon {
      pname = "pystol";
      version = "1.12";
      addonId = "pystol@zacoons.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/4713240/pystol-1.12.xpi";
      sha256 = "9f1dad172d4de55b23e4196a17c1277c4c0bdc20e75373392acd935b2112082f";
      meta = with lib;
      {
        description = "(AKA. PYSToL) shoots temptation in the face";
        license = licenses.unlicense;
        mozPermissions = [ "storage" "*://*.youtube.com/*" ];
        platforms = platforms.all;
      };
    };
    "pywalfox" = buildMozillaXpiAddon {
      pname = "pywalfox";
      version = "2.1.1";
      addonId = "pywalfox@frewacom.org";
      url = "https://addons.mozilla.org/firefox/downloads/file/4834767/pywalfox-2.1.1.xpi";
      sha256 = "b7a7a86d1d49a8309758ce1d38492975abe07a61e3788e2d913c70a4d07758b4";
      meta = with lib;
      {
        homepage = "https://github.com/frewacom/Pywalfox";
        description = "Dynamic theming of Firefox using your Pywal colors";
        license = licenses.mpl20;
        mozPermissions = [
          "nativeMessaging"
          "theme"
          "storage"
          "tabs"
          "alarms"
          "*://*.duckduckgo.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "qr-code-address-bar" = buildMozillaXpiAddon {
      pname = "qr-code-address-bar";
      version = "1.4";
      addonId = "{a218c3db-51ef-4170-804b-eb053fc9a2cd}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4563248/qr_code_address_bar-1.4.xpi";
      sha256 = "2b157be867216517315887e8d91ab894a7d62e6ec750af8c4aaf2b6b7360f936";
      meta = with lib;
      {
        description = "Adds a button to the address bar to get the current url as a qr code";
        license = licenses.gpl3;
        mozPermissions = [ "activeTab" "menus" ];
        platforms = platforms.all;
      };
    };
    "quality-of-rwth" = buildMozillaXpiAddon {
      pname = "quality-of-rwth";
      version = "1.13.0";
      addonId = "quality-of-rwth@RcCookie";
      url = "https://addons.mozilla.org/firefox/downloads/file/4602184/quality_of_rwth-1.13.0.xpi";
      sha256 = "faffb77a83d674666bad5380b4b65bc02f255cfa9d1674cc3812f73cf775ed3b";
      meta = with lib;
      {
        description = "Makes RWTH websites more enjoyable";
        license = licenses.mit;
        mozPermissions = [
          "*://*.rwth-aachen.de/*"
          "*://*.rwth.video/*"
          "storage"
          "downloads"
          "webRequest"
          "webRequestBlocking"
        ];
        platforms = platforms.all;
      };
    };
    "qui" = buildMozillaXpiAddon {
      pname = "qui";
      version = "0.7.0";
      addonId = "qui@s0up4200";
      url = "https://addons.mozilla.org/firefox/downloads/file/5392937/qui-0.7.0.xpi";
      sha256 = "205edcb3639b7dc23f16a62139dc516f20d3230f8237814bae3de8932a7937d6";
      meta = with lib;
      {
        homepage = "https://getqui.com";
        description = "Add torrents to qBittorrent instances managed by qui — right-click any magnet or torrent link to send it directly.";
        license = licenses.mit;
        mozPermissions = [
          "storage"
          "contextMenus"
          "notifications"
          "alarms"
          "activeTab"
          "scripting"
        ];
        platforms = platforms.all;
      };
    };
    "qwant-search" = buildMozillaXpiAddon {
      pname = "qwant-search";
      version = "7.1.2";
      addonId = "qwant-search-firefox@qwant.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/4345028/qwant_the_search_engine-7.1.2.xpi";
      sha256 = "6b19d395926f4dec14c125c58e0f4484766fd575b8863011842e9c14da7844d5";
      meta = with lib;
      {
        homepage = "https://www.qwant.com/";
        description = "With this extension, Qwant becomes your default search engine on your browser! 🚀";
        license = licenses.gpl3;
        mozPermissions = [ "https://*.qwant.com/*" ];
        platforms = platforms.all;
      };
    };
    "qwant-tracker-blocker" = buildMozillaXpiAddon {
      pname = "qwant-tracker-blocker";
      version = "8.1.0";
      addonId = "qwantcomforfirefox@jetpack";
      url = "https://addons.mozilla.org/firefox/downloads/file/4374970/qwantcom_for_firefox-8.1.0.xpi";
      sha256 = "b5d90ab023b849febbea8660848f050401a956b8b236b617271fef6800dc2731";
      meta = with lib;
      {
        homepage = "https://help.qwant.com/en/docs/qwant-search/add-qwant-on-desktop/on-firefox/";
        description = "The Qwant extension sets qwant.com as your default search engine and blocks trackers.";
        license = licenses.gpl3;
        mozPermissions = [
          "declarativeNetRequest"
          "webNavigation"
          "storage"
          "tabs"
          "cookies"
          "https://*.qwant.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "rabattcorner" = buildMozillaXpiAddon {
      pname = "rabattcorner";
      version = "3.1.7";
      addonId = "jid1-7eplFgLu6atoog@jetpack";
      url = "https://addons.mozilla.org/firefox/downloads/file/5408881/rabattcorner-3.1.7.xpi";
      sha256 = "f6f2bae2c50fa9f667fea5f50d937efa30ff783cb0fae5439b45440744a846c6";
      meta = with lib;
      {
        homepage = "https://www.rabattcorner.ch/fr/";
        description = "Rappel cashback + comparaison automatique des prix dans 825+ boutiques – 1 clic, gratuit &amp; respectueux de la vie privée.";
        license = licenses.mpl20;
        mozPermissions = [
          "tabs"
          "storage"
          "webNavigation"
          "webRequest"
          "cookies"
          "alarms"
          "https://*/*"
        ];
        platforms = platforms.all;
      };
    };
    "raindropio" = buildMozillaXpiAddon {
      pname = "raindropio";
      version = "6.8.11";
      addonId = "jid0-adyhmvsP91nUO8pRv0Mn2VKeB84@jetpack";
      url = "https://addons.mozilla.org/firefox/downloads/file/5426304/raindropio-6.8.11.xpi";
      sha256 = "ee1ca6aee935bc91f3affd6cb658a469df0f5bb62e0b1a6bb4fc8badb877ea8e";
      meta = with lib;
      {
        homepage = "https://raindrop.io";
        description = "All-in-one bookmark manager";
        license = licenses.mpl20;
        mozPermissions = [ "contextMenus" "activeTab" "scripting" "storage" ];
        platforms = platforms.all;
      };
    };
    "rather-s-link-shortener" = buildMozillaXpiAddon {
      pname = "rather-s-link-shortener";
      version = "1.14.0";
      addonId = "link-shortener@tommytwolegs.github.io";
      url = "https://addons.mozilla.org/firefox/downloads/file/5142839/rather_s_link_shortener-1.14.0.xpi";
      sha256 = "84232e2ee70cd5786f1117b41d9eb6e74d64680fe22f2a3b11b49f4332d2c64c";
      meta = with lib;
      {
        homepage = "https://github.com/Tommytwolegs/link-shortener";
        description = "A link cleaner. It strips tracking junk from URLs in place, no redirects. Auto-cleans Amazon, YouTube, Booking, Airbnb, Spotify, Facebook, Instagram, X, TikTok, Reddit, and 200+ more. Private, zero data collected.";
        license = licenses.mit;
        mozPermissions = [
          "webNavigation"
          "storage"
          "scripting"
          "contextMenus"
          "activeTab"
          "declarativeNetRequestWithHostAccess"
          "*://*.amazon.com/*"
          "*://*.amazon.co.uk/*"
          "*://*.amazon.ca/*"
          "*://*.amazon.de/*"
          "*://*.amazon.fr/*"
          "*://*.amazon.it/*"
          "*://*.amazon.es/*"
          "*://*.amazon.nl/*"
          "*://*.amazon.se/*"
          "*://*.amazon.pl/*"
          "*://*.amazon.com.tr/*"
          "*://*.amazon.com.au/*"
          "*://*.amazon.co.jp/*"
          "*://*.amazon.in/*"
          "*://*.amazon.sg/*"
          "*://*.amazon.ae/*"
          "*://*.amazon.sa/*"
          "*://*.amazon.eg/*"
          "*://*.amazon.com.mx/*"
          "*://*.amazon.com.br/*"
          "*://*.amazon.com.be/*"
          "*://*.agoda.com/*"
          "*://*.booking.com/*"
          "*://*.expedia.com/*"
          "*://*.expedia.co.uk/*"
          "*://*.expedia.ca/*"
          "*://*.expedia.com.au/*"
          "*://*.expedia.de/*"
          "*://*.expedia.fr/*"
          "*://*.expedia.it/*"
          "*://*.expedia.es/*"
          "*://*.expedia.nl/*"
          "*://*.expedia.com.mx/*"
          "*://*.expedia.com.br/*"
          "*://*.expedia.co.jp/*"
          "*://*.expedia.com.sg/*"
          "*://*.expedia.co.in/*"
          "*://*.airbnb.com/*"
          "*://*.airbnb.co.uk/*"
          "*://*.airbnb.ca/*"
          "*://*.airbnb.com.au/*"
          "*://*.airbnb.de/*"
          "*://*.airbnb.fr/*"
          "*://*.airbnb.it/*"
          "*://*.airbnb.es/*"
          "*://*.airbnb.nl/*"
          "*://*.airbnb.com.mx/*"
          "*://*.airbnb.com.br/*"
          "*://*.airbnb.co.jp/*"
          "*://*.airbnb.com.sg/*"
          "*://*.airbnb.co.in/*"
          "*://*.facebook.com/*"
          "*://fb.watch/*"
          "*://*.instagram.com/*"
          "*://*.youtube.com/*"
          "*://youtu.be/*"
          "*://*.twitter.com/*"
          "*://*.x.com/*"
          "*://*.tiktok.com/*"
          "*://*.reddit.com/*"
          "*://redd.it/*"
          "*://open.spotify.com/*"
          "*://*.linkedin.com/*"
          "*://*.ebay.com/*"
          "*://*.ebay.co.uk/*"
          "*://*.ebay.de/*"
          "*://*.ebay.fr/*"
          "*://*.ebay.it/*"
          "*://*.ebay.es/*"
          "*://*.ebay.nl/*"
          "*://*.ebay.ca/*"
          "*://*.ebay.com.au/*"
          "*://*.ebay.ie/*"
          "*://*.ebay.com.hk/*"
          "*://*.ebay.com.my/*"
          "*://*.ebay.com.sg/*"
          "*://*.ebay.com.tw/*"
          "*://*.ebay.at/*"
          "*://*.ebay.be/*"
          "*://*.ebay.ch/*"
          "*://*.ebay.pl/*"
          "*://*.ebay.com.tr/*"
          "*://*.etsy.com/*"
          "*://*.etsy.de/*"
          "*://*.etsy.fr/*"
          "*://*.etsy.it/*"
          "*://*.etsy.es/*"
          "*://*.etsy.nl/*"
          "*://*.etsy.co.uk/*"
          "*://*.etsy.com.au/*"
          "*://*.etsy.ca/*"
          "*://*.etsy.jp/*"
          "*://*.etsy.pl/*"
          "*://*.etsy.in/*"
          "*://*.etsy.com.br/*"
          "*://*.etsy.com.mx/*"
          "*://*.etsy.ie/*"
          "*://*.threads.net/*"
          "*://*.threads.com/*"
          "*://*.pinterest.com/*"
          "*://*.pinterest.co.uk/*"
          "*://*.pinterest.de/*"
          "*://*.pinterest.fr/*"
          "*://*.pinterest.it/*"
          "*://*.pinterest.es/*"
          "*://*.pinterest.ca/*"
          "*://*.pinterest.com.au/*"
          "*://*.pinterest.com.mx/*"
          "*://*.pinterest.jp/*"
          "*://*.pinterest.nz/*"
          "*://*.pinterest.ie/*"
          "*://*.pinterest.at/*"
          "*://*.pinterest.ch/*"
          "*://*.pinterest.dk/*"
          "*://*.pinterest.nl/*"
          "*://*.pinterest.se/*"
          "*://*.pinterest.ph/*"
          "*://*.pinterest.pt/*"
          "*://pin.it/*"
          "*://*.walmart.com/*"
          "*://*.walmart.ca/*"
          "*://*.target.com/*"
          "*://*.substack.com/*"
          "*://bsky.app/*"
          "*://github.com/*"
          "*://www.github.com/*"
          "*://*.medium.com/*"
          "*://*.quora.com/*"
          "*://*.shopee.com/*"
          "*://*.shopee.sg/*"
          "*://*.shopee.co.id/*"
          "*://*.shopee.co.th/*"
          "*://*.shopee.com.my/*"
          "*://*.shopee.ph/*"
          "*://*.shopee.vn/*"
          "*://*.shopee.tw/*"
          "*://*.shopee.com.br/*"
          "*://*.shopee.com.mx/*"
          "*://*.shopee.cl/*"
          "*://*.shopee.com.co/*"
          "*://shp.ee/*"
          "*://*.lazada.com/*"
          "*://*.lazada.sg/*"
          "*://*.lazada.co.id/*"
          "*://*.lazada.com.my/*"
          "*://*.lazada.co.th/*"
          "*://*.lazada.com.ph/*"
          "*://*.lazada.vn/*"
          "*://*.aliexpress.com/*"
          "*://*.aliexpress.us/*"
          "*://*.temu.com/*"
          "*://*.mercadolibre.com/*"
          "*://*.mercadolibre.com.ar/*"
          "*://*.mercadolibre.com.mx/*"
          "*://*.mercadolibre.cl/*"
          "*://*.mercadolibre.com.co/*"
          "*://*.mercadolibre.com.pe/*"
          "*://*.mercadolibre.com.uy/*"
          "*://*.mercadolibre.com.ve/*"
          "*://*.mercadolibre.com.ec/*"
          "*://*.mercadolivre.com.br/*"
          "*://item.rakuten.co.jp/*"
          "*://*.trip.com/*"
          "*://*.hotels.com/*"
          "*://*.coupang.com/*"
          "*://*.flipkart.com/*"
          "*://*.tokopedia.com/*"
          "*://*.mercari.com/*"
          "*://*.vinted.com/*"
          "*://*.vinted.fr/*"
          "*://*.vinted.de/*"
          "*://*.vinted.co.uk/*"
          "*://*.vinted.pl/*"
          "*://*.vinted.it/*"
          "*://*.vinted.es/*"
          "*://*.vinted.nl/*"
          "*://*.vinted.be/*"
          "*://*.vinted.at/*"
          "*://*.vinted.cz/*"
          "*://*.vinted.sk/*"
          "*://*.vinted.lt/*"
          "*://*.vinted.pt/*"
          "*://*.vinted.se/*"
          "*://*.vinted.dk/*"
          "*://*.vinted.fi/*"
          "*://*.vinted.hu/*"
          "*://*.vinted.ro/*"
          "*://*.allegro.pl/*"
          "*://*.allegro.cz/*"
          "*://*.allegro.sk/*"
          "*://*.allegro.hu/*"
          "*://*.vrbo.com/*"
          "*://store.steampowered.com/*"
          "*://*.imdb.com/*"
          "*://*.stackoverflow.com/*"
          "*://*.stackexchange.com/*"
          "*://*.superuser.com/*"
          "*://*.serverfault.com/*"
          "*://*.askubuntu.com/*"
          "*://*.wikipedia.org/*"
          "*://*.goodreads.com/*"
          "*://*.soundcloud.com/*"
          "*://music.apple.com/*"
          "*://podcasts.apple.com/*"
          "*://*.twitch.tv/*"
          "*://*.wayfair.com/*"
          "*://*.wayfair.ca/*"
          "*://*.wayfair.co.uk/*"
          "*://*.wayfair.de/*"
          "*://*.bestbuy.com/*"
          "*://*.bestbuy.ca/*"
          "*://*.bandcamp.com/*"
          "*://*.letterboxd.com/*"
          "*://*.vimeo.com/*"
          "*://*.dailymotion.com/*"
          "*://dai.ly/*"
          "*://*.waze.com/*"
          "*://*.zillow.com/*"
          "*://*.redfin.com/*"
          "*://*.realtor.com/*"
          "*://*.indeed.com/*"
          "*://*.glassdoor.com/*"
          "*://*.poshmark.com/*"
          "*://*.depop.com/*"
          "*://*.stockx.com/*"
          "*://*.goat.com/*"
          "*://*.grailed.com/*"
          "*://*.rottentomatoes.com/*"
          "*://*.metacritic.com/*"
          "*://*.genius.com/*"
          "*://*.discogs.com/*"
          "*://*.deezer.com/*"
          "*://*.tidal.com/*"
          "*://*.pandora.com/*"
          "*://*.gitlab.com/*"
          "*://*.bitbucket.org/*"
          "*://*.npmjs.com/*"
          "*://*.pypi.org/*"
          "*://hub.docker.com/*"
          "*://*.huggingface.co/*"
          "*://*.kaggle.com/*"
          "*://*.dropbox.com/*"
          "*://*.box.com/*"
          "*://*.wetransfer.com/*"
          "*://*.mediafire.com/*"
          "*://*.behance.net/*"
          "*://*.dribbble.com/*"
          "*://*.artstation.com/*"
          "*://*.flickr.com/*"
          "*://*.unsplash.com/*"
          "*://*.pexels.com/*"
          "*://*.deviantart.com/*"
          "*://*.pixiv.net/*"
          "*://*.pixabay.com/*"
          "*://*.shutterstock.com/*"
          "*://*.gettyimages.com/*"
          "*://*.freepik.com/*"
          "*://*.giphy.com/*"
          "*://*.tenor.com/*"
          "*://*.vsco.co/*"
          "*://*.smugmug.com/*"
          "*://stock.adobe.com/*"
          "*://*.alamy.com/*"
          "*://*.vecteezy.com/*"
          "*://*.istockphoto.com/*"
          "*://*.dreamstime.com/*"
          "*://*.imgur.com/*"
          "*://*.rumble.com/*"
          "*://*.kick.com/*"
          "*://*.crunchyroll.com/*"
          "*://*.odysee.com/*"
          "*://*.myanimelist.net/*"
          "*://*.bitchute.com/*"
          "*://*.newgrounds.com/*"
          "*://*.coursera.org/*"
          "*://*.udemy.com/*"
          "*://*.khanacademy.org/*"
          "*://*.edx.org/*"
          "*://*.skillshare.com/*"
          "*://*.brilliant.org/*"
          "*://*.tripadvisor.com/*"
          "*://*.tripadvisor.co.uk/*"
          "*://*.tripadvisor.ca/*"
          "*://*.tripadvisor.com.au/*"
          "*://*.tripadvisor.fr/*"
          "*://*.tripadvisor.de/*"
          "*://*.tripadvisor.it/*"
          "*://*.tripadvisor.es/*"
          "*://*.tripadvisor.in/*"
          "*://*.tripadvisor.nl/*"
          "*://*.tripadvisor.ie/*"
          "*://*.tripadvisor.com.sg/*"
          "*://*.tripadvisor.com.my/*"
          "*://*.tripadvisor.com.br/*"
          "*://*.tripadvisor.com.mx/*"
          "*://*.meesho.com/*"
          "*://*.carousell.com/*"
          "*://*.carousell.sg/*"
          "*://*.carousell.com.hk/*"
          "*://*.carousell.com.my/*"
          "*://*.carousell.ph/*"
          "*://*.carousell.tw/*"
          "*://*.taobao.com/*"
          "*://*.tmall.com/*"
          "*://item.jd.com/*"
          "*://*.leboncoin.fr/*"
          "*://*.olx.pl/*"
          "*://*.olx.ro/*"
          "*://*.olx.bg/*"
          "*://*.olx.ua/*"
          "*://*.olx.pt/*"
          "*://*.olx.kz/*"
          "*://*.wallapop.com/*"
          "*://*.marktplaats.nl/*"
          "*://*.kleinanzeigen.de/*"
          "*://*.zalando.de/*"
          "*://*.zalando.fr/*"
          "*://*.zalando.it/*"
          "*://*.zalando.es/*"
          "*://*.zalando.nl/*"
          "*://*.zalando.pl/*"
          "*://*.zalando.co.uk/*"
          "*://*.zalando.at/*"
          "*://*.zalando.ch/*"
          "*://*.zalando.be/*"
          "*://*.zalando.se/*"
          "*://*.zalando.dk/*"
          "*://*.zalando.fi/*"
          "*://*.zalando.no/*"
          "*://*.zalando.cz/*"
          "*://*.zalando.ie/*"
          "*://*.netflix.com/*"
          "*://*.roblox.com/*"
          "*://*.fandom.com/*"
          "*://*.bilibili.com/*"
          "*://b23.tv/*"
          "*://*.shein.com/*"
          "*://*.shein.co.uk/*"
          "*://*.shein.com.mx/*"
          "*://*.shein.com.br/*"
          "*://*.shein.tw/*"
          "*://*.shein.se/*"
          "*://*.shein.pl/*"
          "*://news.yahoo.co.jp/*"
          "*://*.nytimes.com/*"
          "*://*.washingtonpost.com/*"
          "*://*.wsj.com/*"
          "*://*.bloomberg.com/*"
          "*://*.cnn.com/*"
          "*://*.foxnews.com/*"
          "*://*.npr.org/*"
          "*://*.cbc.ca/*"
          "*://*.theglobeandmail.com/*"
          "*://*.globo.com/*"
          "*://*.clarin.com/*"
          "*://*.infobae.com/*"
          "*://*.theguardian.com/*"
          "*://*.bbc.com/*"
          "*://*.bbc.co.uk/*"
          "*://*.dailymail.co.uk/*"
          "*://*.telegraph.co.uk/*"
          "*://*.independent.co.uk/*"
          "*://*.ft.com/*"
          "*://*.economist.com/*"
          "*://*.lemonde.fr/*"
          "*://*.lefigaro.fr/*"
          "*://*.france24.com/*"
          "*://*.euronews.com/*"
          "*://*.dw.com/*"
          "*://*.spiegel.de/*"
          "*://*.bild.de/*"
          "*://*.elpais.com/*"
          "*://*.elmundo.es/*"
          "*://*.corriere.it/*"
          "*://*.repubblica.it/*"
          "*://*.indiatimes.com/*"
          "*://*.thehindu.com/*"
          "*://*.ndtv.com/*"
          "*://*.indianexpress.com/*"
          "*://*.asahi.com/*"
          "*://*.nikkei.com/*"
          "*://*.nhk.or.jp/*"
          "*://*.scmp.com/*"
          "*://*.straitstimes.com/*"
          "*://*.channelnewsasia.com/*"
          "*://*.abc.net.au/*"
          "*://*.smh.com.au/*"
          "*://*.news.com.au/*"
          "*://*.chosun.com/*"
          "*://*.aljazeera.com/*"
          "*://*.timesofisrael.com/*"
          "*://*.haaretz.com/*"
          "*://*.arabnews.com/*"
          "*://*.news24.com/*"
          "*://*.reuters.com/*"
          "*://*.apnews.com/*"
          "*://www.google.com/*"
          "*://google.com/*"
          "*://www.bing.com/*"
          "*://bing.com/*"
          "*://cn.bing.com/*"
          "*://duckduckgo.com/*"
          "*://html.duckduckgo.com/*"
          "*://lite.duckduckgo.com/*"
          "*://*.naver.com/*"
          "*://naver.com/*"
          "*://*.weather.com/*"
          "*://weather.com/*"
          "*://*.samsung.com/*"
          "*://samsung.com/*"
          "*://docs.google.com/*"
          "*://drive.google.com/*"
          "*://*.kayak.com/*"
          "*://*.kayak.co.uk/*"
          "*://*.kayak.de/*"
          "*://*.kayak.fr/*"
          "*://*.kayak.es/*"
          "*://*.kayak.it/*"
          "*://*.kayak.nl/*"
          "*://*.kayak.ca/*"
          "*://*.kayak.com.au/*"
          "*://*.kayak.co.in/*"
          "*://*.kayak.com.br/*"
          "*://*.kayak.com.mx/*"
          "*://*.skyscanner.net/*"
          "*://*.skyscanner.com/*"
          "*://*.skyscanner.co.uk/*"
          "*://*.skyscanner.de/*"
          "*://*.skyscanner.fr/*"
          "*://*.skyscanner.es/*"
          "*://*.skyscanner.it/*"
          "*://*.skyscanner.nl/*"
          "*://*.skyscanner.co.in/*"
          "*://*.skyscanner.com.au/*"
          "*://*.skyscanner.jp/*"
          "*://*.skyscanner.ca/*"
          "*://*.skyscanner.com.mx/*"
          "*://*.skyscanner.com.br/*"
          "*://*.flightaware.com/*"
          "*://*.flightradar24.com/*"
          "*://*.fr24.com/*"
          "*://*.delta.com/*"
          "*://*.united.com/*"
          "*://*.aa.com/*"
          "*://*.southwest.com/*"
          "*://*.jetblue.com/*"
          "*://*.alaskaair.com/*"
          "*://*.ryanair.com/*"
          "*://*.easyjet.com/*"
          "*://*.lufthansa.com/*"
          "*://*.britishairways.com/*"
          "*://*.emirates.com/*"
          "*://*.qatarairways.com/*"
          "*://*.ticketmaster.com/*"
          "*://*.stubhub.com/*"
          "*://*.seatgeek.com/*"
          "*://*.axs.com/*"
          "*://*.doordash.com/*"
          "*://*.ubereats.com/*"
          "*://*.grubhub.com/*"
          "*://*.instacart.com/*"
          "*://*.app.netsuite.com/*"
          "*://*.atlassian.net/*"
          "*://*.notion.so/*"
          "*://*.notion.site/*"
          "*://*.loom.com/*"
          "*://*.figma.com/*"
          "*://*.primevideo.com/*"
          "*://*.ecosia.org/*"
          "*://ecosia.org/*"
          "*://*.startpage.com/*"
          "*://startpage.com/*"
          "*://search.brave.com/*"
          "*://*.kagi.com/*"
          "*://kagi.com/*"
          "*://pubmed.ncbi.nlm.nih.gov/*"
          "*://scholar.google.com/*"
          "*://*.researchgate.net/*"
          "*://researchgate.net/*"
          "*://*.yelp.com/*"
          "*://*.yelp.ca/*"
          "*://*.yelp.co.uk/*"
          "*://*.yelp.de/*"
          "*://*.yelp.fr/*"
          "*://*.yelp.it/*"
          "*://*.yelp.es/*"
          "*://*.yelp.ie/*"
          "*://*.yelp.com.au/*"
          "*://play.google.com/*"
          "*://apps.apple.com/*"
          "*://*.ups.com/*"
          "*://*.fedex.com/*"
          "*://*.usps.com/*"
          "*://*.dhl.com/*"
          "*://*.dhl.de/*"
          "*://*.kickstarter.com/*"
          "*://*.gofundme.com/*"
          "*://*.patreon.com/*"
          "*://*.meetup.com/*"
          "*://*.allrecipes.com/*"
          "*://*.seriouseats.com/*"
          "*://*.foodnetwork.com/*"
          "*://*.bbcgoodfood.com/*"
          "*://*.costco.com/*"
          "*://*.costco.ca/*"
          "*://*.homedepot.com/*"
          "*://*.homedepot.ca/*"
          "*://*.lowes.com/*"
          "*://*.ikea.com/*"
          "*://*.nike.com/*"
          "*://*.adidas.com/*"
          "*://*.adidas.de/*"
          "*://*.adidas.co.uk/*"
          "*://*.epicgames.com/*"
          "*://*.gog.com/*"
          "*://*.humblebundle.com/*"
          "*://*.itch.io/*"
          "*://*.accuweather.com/*"
          "*://*.wunderground.com/*"
          "*://*.espn.com/*"
          "*://*.flashscore.com/*"
          "*://*.sofascore.com/*"
          "*://*.zhihu.com/*"
          "*://*.weibo.com/*"
          "*://*.myshopify.com/*"
          "*://*.godaddy.com/*"
          "*://*.producthunt.com/*"
          "*://*.change.org/*"
          "*://*.eventbrite.com/*"
          "*://*.eventbrite.co.uk/*"
          "*://*.eventbrite.ca/*"
          "*://*.eventbrite.com.au/*"
          "*://*.eventbrite.de/*"
          "*://*.eventbrite.fr/*"
          "*://*.eventbrite.es/*"
          "*://*.eventbrite.it/*"
          "*://*.eventbrite.nl/*"
          "*://*.eventbrite.ie/*"
          "*://search.yahoo.co.jp/*"
          "*://*.nicovideo.jp/*"
          "*://*.daum.net/*"
          "*://*.gmarket.co.kr/*"
          "*://*.11st.co.kr/*"
          "*://*.myntra.com/*"
          "*://*.zomato.com/*"
          "*://*.swiggy.com/*"
          "*://*.bol.com/*"
          "*://*.otto.de/*"
          "*://*.mediamarkt.de/*"
          "*://*.mediamarkt.at/*"
          "*://*.mediamarkt.es/*"
          "*://*.mediamarkt.nl/*"
          "*://*.cdiscount.com/*"
          "*://*.fnac.com/*"
          "*://*.trendyol.com/*"
          "*://*.hepsiburada.com/*"
          "*://*.noon.com/*"
          "*://*.jumia.com.ng/*"
          "*://*.jumia.co.ke/*"
          "*://*.jumia.com.eg/*"
          "*://*.jumia.ma/*"
          "*://*.daraz.pk/*"
          "*://*.daraz.lk/*"
          "*://*.daraz.com.bd/*"
          "*://*.daraz.com.np/*"
          "*://*.americanas.com.br/*"
          "*://*.magazineluiza.com.br/*"
          "*://*.wildberries.ru/*"
          "*://*.ozon.ru/*"
          "*://*.avito.ru/*"
        ];
        platforms = platforms.all;
      };
    };
    "re-enable-right-click" = buildMozillaXpiAddon {
      pname = "re-enable-right-click";
      version = "0.7.1";
      addonId = "{278b0ae0-da9d-4cc6-be81-5aa7f3202672}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5407245/re_enable_right_click-0.7.1.xpi";
      sha256 = "ebd5856e39d61a7a23c739bc41a03c3fabd31b88bf6b63aafeec921706aa12b1";
      meta = with lib;
      {
        homepage = "https://webextension.org/listing/allow-right-click.html";
        description = "Re-enable the possibility to use the context menu on sites that overrides it";
        license = licenses.mpl20;
        mozPermissions = [
          "storage"
          "activeTab"
          "scripting"
          "contextMenus"
          "notifications"
        ];
        platforms = platforms.all;
      };
    };
    "react-devtools" = buildMozillaXpiAddon {
      pname = "react-devtools";
      version = "8.0.1";
      addonId = "@react-devtools";
      url = "https://addons.mozilla.org/firefox/downloads/file/5402284/react_devtools-8.0.1.xpi";
      sha256 = "f4253a29d41b48cd840dbe97a65f27ac96f228ff0be91d923419f3c7a301e52d";
      meta = with lib;
      {
        homepage = "https://github.com/facebook/react";
        description = "React Developer Tools is a tool that allows you to inspect a React tree, including the component hierarchy, props, state, and more. To get started, just open the Firefox devtools and switch to the \"⚛️ Components\" or \"⚛️ Profiler\" tab.";
        license = licenses.mit;
        mozPermissions = [
          "scripting"
          "storage"
          "tabs"
          "clipboardWrite"
          "devtools"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "read-aloud" = buildMozillaXpiAddon {
      pname = "read-aloud";
      version = "1.87.0";
      addonId = "{ddc62400-f22d-4dd3-8b4a-05837de53c2e}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5510238/read_aloud-1.87.0.xpi";
      sha256 = "c7efa99f9cc6c7ec810004b3b7961429da63944610f077953a434ca4e23e0e25";
      meta = with lib;
      {
        description = "Read out loud the current web-page article with one click. Supports 40+ languages.";
        license = licenses.gpl3;
        mozPermissions = [
          "activeTab"
          "menus"
          "identity"
          "storage"
          "https://translate.google.com/"
          "https://*.ttstool.com/*"
          "https://piper.ttstool.com/"
          "https://supertonic.ttstool.com/"
          "https://pocket.ttstool.com/"
          "https://neutts.ttstool.com/"
          "https://nghitts.ttstool.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "read-on-remarkable-unofficial" = buildMozillaXpiAddon {
      pname = "read-on-remarkable-unofficial";
      version = "0.2";
      addonId = "remarkable-firefox@lilleengen.io";
      url = "https://addons.mozilla.org/firefox/downloads/file/4056608/read_on_remarkable_unofficial-0.2.xpi";
      sha256 = "00c21c65ad63dbc683d15f3bc359bc9f26e93ecabcdb78adf237421ff0d144eb";
      meta = with lib;
      {
        description = "Unofficial extension letting you read web articles on your reMarkable with a click.";
        license = licenses.mpl20;
        mozPermissions = [ "activeTab" "scripting" "storage" ];
        platforms = platforms.all;
      };
    };
    "readeck" = buildMozillaXpiAddon {
      pname = "readeck";
      version = "2.6.3";
      addonId = "readeck@readeck.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/4751337/readeck-2.6.3.xpi";
      sha256 = "d5f9b1a25856133048ff0a96f7d2b5abe0beb3ce890a61ae1a64f8ab2b0facaf";
      meta = with lib;
      {
        homepage = "https://readeck.org/en/";
        description = "Readeck companion browser extension";
        license = licenses.lgpl3;
        mozPermissions = [
          "activeTab"
          "contextMenus"
          "scripting"
          "storage"
          "webRequest"
        ];
        platforms = platforms.all;
      };
    };
    "readingruler" = buildMozillaXpiAddon {
      pname = "readingruler";
      version = "1.8";
      addonId = "{e1cad622-f77c-4035-8137-33b8296e5c9d}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4001032/readingruler-1.8.xpi";
      sha256 = "3baed915dacd20dd6f2b292afaa256ad9bc0fb346da6bb4f749b3d8c2c3f735d";
      meta = with lib;
      {
        homepage = "https://github.com/orentrutner/reading-ruler";
        description = "Highlights the line of text you are reading.";
        license = licenses.gpl3;
        mozPermissions = [ "storage" "tabs" "http://*/*" "https://*/*" ];
        platforms = platforms.all;
      };
    };
    "readwise-highlighter" = buildMozillaXpiAddon {
      pname = "readwise-highlighter";
      version = "0.18.4";
      addonId = "team@readwise.io";
      url = "https://addons.mozilla.org/firefox/downloads/file/5415540/readwise_highlighter-0.18.4.xpi";
      sha256 = "c48bf3d820609ccf76588beca29ef496adffe034cd685eb5304aa3c7ca3e8b25";
      meta = with lib;
      {
        homepage = "https://read.readwise.io";
        description = "The Readwise Highlighter is the official browser extension made by and maintained by the Readwise team that saves articles to your Reader account and enables you to optionally highlight the open web.";
        license = {
          shortName = "allrightsreserved";
          fullName = "All Rights Reserved";
          url = "https://en.wikipedia.org/w/index.php?title=All_rights_reserved&oldid=1101263186";
          free = false;
        };
        mozPermissions = [
          "activeTab"
          "contextMenus"
          "notifications"
          "storage"
          "tabs"
          "unlimitedStorage"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "recap" = buildMozillaXpiAddon {
      pname = "recap";
      version = "2.8.10";
      addonId = "info@recapthelaw.org";
      url = "https://addons.mozilla.org/firefox/downloads/file/5419127/recap_195534-2.8.10.xpi";
      sha256 = "f10093bbcd0a0dda42b7ee08dcfc9e590d201aefe2fde2028ea7895e416864c7";
      meta = with lib;
      {
        homepage = "https://free.law/recap/";
        description = "Turning PACER Around since 2009 to make it better and cheaper.";
        license = licenses.gpl3;
        mozPermissions = [
          "notifications"
          "storage"
          "unlimitedStorage"
          "activeTab"
          "tabs"
          "cookies"
          "scripting"
          "*://*.uscourts.gov/*"
          "*://ca1-showdoc.azurewebsites.us/*"
          "*://ca2-showdoc.azurewebsites.us/*"
          "*://ca3-showdoc.azurewebsites.us/*"
          "*://ca4-showdoc.azurewebsites.us/*"
          "*://ca5-showdoc.azurewebsites.us/*"
          "*://ca6-showdoc.azurewebsites.us/*"
          "*://ca7-showdoc.azurewebsites.us/*"
          "*://ca8-showdoc.azurewebsites.us/*"
          "*://ca9-showdoc.azurewebsites.us/*"
          "*://ca10-showdoc.azurewebsites.us/*"
          "*://ca11-showdoc.azurewebsites.us/*"
          "*://cafc-showdoc.azurewebsites.us/*"
          "*://cadc-showdoc.azurewebsites.us/*"
          "*://ca1-showdocservices.azurewebsites.us/*"
          "*://ca2-showdocservices.azurewebsites.us/*"
          "*://ca3-showdocservices.azurewebsites.us/*"
          "*://ca4-showdocservices.azurewebsites.us/*"
          "*://ca5-showdocservices.azurewebsites.us/*"
          "*://ca6-showdocservices.azurewebsites.us/*"
          "*://ca7-showdocservices.azurewebsites.us/*"
          "*://ca8-showdocservices.azurewebsites.us/*"
          "*://ca9-showdocservices.azurewebsites.us/*"
          "*://ca10-showdocservices.azurewebsites.us/*"
          "*://ca11-showdocservices.azurewebsites.us/*"
          "*://cafc-showdocservices.azurewebsites.us/*"
          "*://cadc-showdocservices.azurewebsites.us/*"
          "*://ca1-portal.powerappsportals.us/*"
          "*://ca2-portal.powerappsportals.us/*"
          "*://ca3-portal.powerappsportals.us/*"
          "*://ca4-portal.powerappsportals.us/*"
          "*://ca5-portal.powerappsportals.us/*"
          "*://ca6-portal.powerappsportals.us/*"
          "*://ca7-portal.powerappsportals.us/*"
          "*://ca8-portal.powerappsportals.us/*"
          "*://ca9-portal.powerappsportals.us/*"
          "*://ca10-portal.powerappsportals.us/*"
          "*://ca11-portal.powerappsportals.us/*"
          "*://cafc-portal.powerappsportals.us/*"
          "*://cadc-portal.powerappsportals.us/*"
          "*://ca1.fedcourts.us/*"
          "*://ca2.fedcourts.us/*"
          "*://ca3.fedcourts.us/*"
          "*://ca4.fedcourts.us/*"
          "*://ca5.fedcourts.us/*"
          "*://ca6.fedcourts.us/*"
          "*://ca7.fedcourts.us/*"
          "*://ca8.fedcourts.us/*"
          "*://ca9.fedcourts.us/*"
          "*://ca10.fedcourts.us/*"
          "*://ca11.fedcourts.us/*"
          "*://cafc.fedcourts.us/*"
          "*://cadc.fedcourts.us/*"
          "https://www.courtlistener.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "recoll-we" = buildMozillaXpiAddon {
      pname = "recoll-we";
      version = "2.1";
      addonId = "recoll-we@recoll-org";
      url = "https://addons.mozilla.org/firefox/downloads/file/3750059/recoll_we-2.1.xpi";
      sha256 = "6297f0ee0d167fa9815f0265d3e87ecac0a001d8c5b30e50d947e3b1996b4fd6";
      meta = with lib;
      {
        homepage = "https://www.lesbonscomptes.com/recoll/";
        description = "Enqueue visited WEB pages for storage and indexing by Recoll.";
        license = licenses.gpl2;
        mozPermissions = [
          "activeTab"
          "tabs"
          "webNavigation"
          "contextMenus"
          "notifications"
          "storage"
          "downloads"
          "*://*/*"
        ];
        platforms = platforms.all;
      };
    };
    "reddit-comment-collapser" = buildMozillaXpiAddon {
      pname = "reddit-comment-collapser";
      version = "7.0.1";
      addonId = "{a5b2e636-07e5-4331-93c1-6cf4074356c8}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5037582/reddit_comment_collapser-7.0.1.xpi";
      sha256 = "7724175a05f4057d539d66796e10d992ee59e6fd54abe598c521ac40517b27f6";
      meta = with lib;
      {
        homepage = "https://github.com/tom-james-watson/reddit-comment-collapser";
        description = "An easier way to collapse and get around comment threads on old and new Reddit.";
        license = licenses.mit;
        mozPermissions = [ "storage" "https://*.reddit.com/*" ];
        platforms = platforms.all;
      };
    };
    "reddit-enhancement-suite" = buildMozillaXpiAddon {
      pname = "reddit-enhancement-suite";
      version = "5.26.3";
      addonId = "jid1-xUfzOsOFlzSOXg@jetpack";
      url = "https://addons.mozilla.org/firefox/downloads/file/5194564/reddit_enhancement_suite-5.26.3.xpi";
      sha256 = "3957d651e786ec4d98d17d13917cb7bc0d57e552660b5530a3f3293d1e8401d8";
      meta = with lib;
      {
        homepage = "https://redditenhancementsuite.com/";
        description = "Reddit Enhancement Suite (RES) is a suite of tools to enhance your Reddit browsing experience.";
        license = licenses.gpl3;
        mozPermissions = [
          "https://*.reddit.com/*"
          "cookies"
          "identity"
          "tabs"
          "history"
          "storage"
          "scripting"
          "unlimitedStorage"
        ];
        platforms = platforms.all;
      };
    };
    "reddit-moderator-toolbox" = buildMozillaXpiAddon {
      pname = "reddit-moderator-toolbox";
      version = "6.1.25";
      addonId = "yes@jetpack";
      url = "https://addons.mozilla.org/firefox/downloads/file/4685327/reddit_moderator_toolbox-6.1.25.xpi";
      sha256 = "4bfeed18d1b1ce336120dcb90fa9ef0744ff0b64e4104a54ef0f49ad5ca34d2d";
      meta = with lib;
      {
        homepage = "https://www.reddit.com/r/toolbox";
        description = "This is bundled extension of the /r/toolbox moderator tools for reddit.com\n\nContaining:\n\nMod Tools Enhanced\nMod Button\nMod Mail Pro\nMod Domain Tagger\nToolbox Notifier\nMod User Notes\nToolbox Config";
        license = licenses.asl20;
        mozPermissions = [
          "https://*.reddit.com/"
          "https://old.reddit.com/"
          "https://oauth.reddit.com/"
          "https://mod.reddit.com/"
          "cookies"
          "tabs"
          "storage"
          "unlimitedStorage"
          "notifications"
          "webNavigation"
          "alarms"
          "https://*.reddit.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "redirect-shorts-to-youtube" = buildMozillaXpiAddon {
      pname = "redirect-shorts-to-youtube";
      version = "1.0";
      addonId = "{3e4b8f2c-e9b5-482b-b20e-93bc9623a86c}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3873915/redirect_shorts_to_youtube-1.0.xpi";
      sha256 = "7e1d24c3e6e398c6a7f871808588afc44ffbaf599bd14ebd12369f51052ffdb6";
      meta = with lib;
      {
        description = "Redirects YouTube Shorts to YouTube by changing url from \"https://www.youtube.com/shorts/\" to \"https://www.youtube.com/watch?v=\".";
        license = licenses.mpl20;
        mozPermissions = [ "*://www.youtube.com/shorts/*" ];
        platforms = platforms.all;
      };
    };
    "redirect-to-wiki-gg" = buildMozillaXpiAddon {
      pname = "redirect-to-wiki-gg";
      version = "1.8.2";
      addonId = "genericredirector@ark.wiki.gg";
      url = "https://addons.mozilla.org/firefox/downloads/file/4583845/redirect_to_wiki_gg-1.8.2.xpi";
      sha256 = "579a2f6667b9af6709b8b048a730e24875dc272b6383793e82a4cb7cfadd1d78";
      meta = with lib;
      {
        homepage = "https://wiki.gg";
        description = "Redirects all requests from wikis that have moved to wiki.gg from their former host.";
        license = licenses.mit;
        mozPermissions = [
          "storage"
          "*://*.gamepedia.com/*"
          "*://*.fandom.com/*"
          "webNavigation"
          "https://www.google.ad/search*"
          "https://www.google.ae/search*"
          "https://www.google.al/search*"
          "https://www.google.am/search*"
          "https://www.google.as/search*"
          "https://www.google.at/search*"
          "https://www.google.az/search*"
          "https://www.google.ba/search*"
          "https://www.google.be/search*"
          "https://www.google.bf/search*"
          "https://www.google.bg/search*"
          "https://www.google.bi/search*"
          "https://www.google.bj/search*"
          "https://www.google.bs/search*"
          "https://www.google.bt/search*"
          "https://www.google.by/search*"
          "https://www.google.ca/search*"
          "https://www.google.cat/search*"
          "https://www.google.cd/search*"
          "https://www.google.cf/search*"
          "https://www.google.cg/search*"
          "https://www.google.ch/search*"
          "https://www.google.ci/search*"
          "https://www.google.cl/search*"
          "https://www.google.cm/search*"
          "https://www.google.cn/search*"
          "https://www.google.co.ao/search*"
          "https://www.google.co.bw/search*"
          "https://www.google.co.ck/search*"
          "https://www.google.co.cr/search*"
          "https://www.google.co.id/search*"
          "https://www.google.co.il/search*"
          "https://www.google.co.in/search*"
          "https://www.google.co.jp/search*"
          "https://www.google.co.ke/search*"
          "https://www.google.co.kr/search*"
          "https://www.google.co.ls/search*"
          "https://www.google.co.ma/search*"
          "https://www.google.co.mz/search*"
          "https://www.google.co.nz/search*"
          "https://www.google.co.th/search*"
          "https://www.google.co.tz/search*"
          "https://www.google.co.ug/search*"
          "https://www.google.co.uk/search*"
          "https://www.google.co.uz/search*"
          "https://www.google.co.ve/search*"
          "https://www.google.co.vi/search*"
          "https://www.google.co.za/search*"
          "https://www.google.co.zm/search*"
          "https://www.google.co.zw/search*"
          "https://www.google.com.af/search*"
          "https://www.google.com.ag/search*"
          "https://www.google.com.ai/search*"
          "https://www.google.com.ar/search*"
          "https://www.google.com.au/search*"
          "https://www.google.com.bd/search*"
          "https://www.google.com.bh/search*"
          "https://www.google.com.bn/search*"
          "https://www.google.com.bo/search*"
          "https://www.google.com.br/search*"
          "https://www.google.com.bz/search*"
          "https://www.google.com.co/search*"
          "https://www.google.com.cu/search*"
          "https://www.google.com.cy/search*"
          "https://www.google.com.do/search*"
          "https://www.google.com.ec/search*"
          "https://www.google.com.eg/search*"
          "https://www.google.com.et/search*"
          "https://www.google.com.fj/search*"
          "https://www.google.com.gh/search*"
          "https://www.google.com.gi/search*"
          "https://www.google.com.gt/search*"
          "https://www.google.com.hk/search*"
          "https://www.google.com.jm/search*"
          "https://www.google.com.kh/search*"
          "https://www.google.com.kw/search*"
          "https://www.google.com.lb/search*"
          "https://www.google.com.ly/search*"
          "https://www.google.com.mm/search*"
          "https://www.google.com.mt/search*"
          "https://www.google.com.mx/search*"
          "https://www.google.com.my/search*"
          "https://www.google.com.na/search*"
          "https://www.google.com.ng/search*"
          "https://www.google.com.ni/search*"
          "https://www.google.com.np/search*"
          "https://www.google.com.om/search*"
          "https://www.google.com.pa/search*"
          "https://www.google.com.pe/search*"
          "https://www.google.com.pg/search*"
          "https://www.google.com.ph/search*"
          "https://www.google.com.pk/search*"
          "https://www.google.com.pr/search*"
          "https://www.google.com.py/search*"
          "https://www.google.com.qa/search*"
          "https://www.google.com.sa/search*"
          "https://www.google.com.sb/search*"
          "https://www.google.com.sg/search*"
          "https://www.google.com.sl/search*"
          "https://www.google.com.sv/search*"
          "https://www.google.com.tj/search*"
          "https://www.google.com.tr/search*"
          "https://www.google.com.tw/search*"
          "https://www.google.com.ua/search*"
          "https://www.google.com.uy/search*"
          "https://www.google.com.vc/search*"
          "https://www.google.com.vn/search*"
          "https://www.google.com/search*"
          "https://www.google.cv/search*"
          "https://www.google.cz/search*"
          "https://www.google.de/search*"
          "https://www.google.dj/search*"
          "https://www.google.dk/search*"
          "https://www.google.dm/search*"
          "https://www.google.dz/search*"
          "https://www.google.ee/search*"
          "https://www.google.es/search*"
          "https://www.google.fi/search*"
          "https://www.google.fm/search*"
          "https://www.google.fr/search*"
          "https://www.google.ga/search*"
          "https://www.google.ge/search*"
          "https://www.google.gg/search*"
          "https://www.google.gl/search*"
          "https://www.google.gm/search*"
          "https://www.google.gr/search*"
          "https://www.google.gy/search*"
          "https://www.google.hn/search*"
          "https://www.google.hr/search*"
          "https://www.google.ht/search*"
          "https://www.google.hu/search*"
          "https://www.google.ie/search*"
          "https://www.google.im/search*"
          "https://www.google.iq/search*"
          "https://www.google.is/search*"
          "https://www.google.it/search*"
          "https://www.google.je/search*"
          "https://www.google.jo/search*"
          "https://www.google.kg/search*"
          "https://www.google.ki/search*"
          "https://www.google.kz/search*"
          "https://www.google.la/search*"
          "https://www.google.li/search*"
          "https://www.google.lk/search*"
          "https://www.google.lt/search*"
          "https://www.google.lu/search*"
          "https://www.google.lv/search*"
          "https://www.google.md/search*"
          "https://www.google.me/search*"
          "https://www.google.mg/search*"
          "https://www.google.mk/search*"
          "https://www.google.ml/search*"
          "https://www.google.mn/search*"
          "https://www.google.ms/search*"
          "https://www.google.mu/search*"
          "https://www.google.mv/search*"
          "https://www.google.mw/search*"
          "https://www.google.ne/search*"
          "https://www.google.nl/search*"
          "https://www.google.no/search*"
          "https://www.google.nr/search*"
          "https://www.google.nu/search*"
          "https://www.google.pl/search*"
          "https://www.google.pn/search*"
          "https://www.google.ps/search*"
          "https://www.google.pt/search*"
          "https://www.google.ro/search*"
          "https://www.google.rs/search*"
          "https://www.google.ru/search*"
          "https://www.google.rw/search*"
          "https://www.google.sc/search*"
          "https://www.google.se/search*"
          "https://www.google.sh/search*"
          "https://www.google.si/search*"
          "https://www.google.sk/search*"
          "https://www.google.sm/search*"
          "https://www.google.sn/search*"
          "https://www.google.so/search*"
          "https://www.google.sr/search*"
          "https://www.google.st/search*"
          "https://www.google.td/search*"
          "https://www.google.tg/search*"
          "https://www.google.tl/search*"
          "https://www.google.tm/search*"
          "https://www.google.tn/search*"
          "https://www.google.to/search*"
          "https://www.google.tt/search*"
          "https://www.google.vg/search*"
          "https://www.google.vu/search*"
          "https://www.google.ws/search*"
          "https://*.duckduckgo.com/*"
          "https://*.fandom.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "redirector" = buildMozillaXpiAddon {
      pname = "redirector";
      version = "3.5.3";
      addonId = "redirector@einaregilsson.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/3535009/redirector-3.5.3.xpi";
      sha256 = "eddbd3d5944e748d0bd6ecb6d9e9cf0e0c02dced6f42db21aab64190e71c0f71";
      meta = with lib;
      {
        homepage = "http://einaregilsson.com/redirector/";
        description = "Automatically redirects to user-defined urls on certain pages";
        license = licenses.mit;
        mozPermissions = [
          "webRequest"
          "webRequestBlocking"
          "webNavigation"
          "storage"
          "tabs"
          "http://*/*"
          "https://*/*"
          "notifications"
        ];
        platforms = platforms.all;
      };
    };
    "reduxdevtools" = buildMozillaXpiAddon {
      pname = "reduxdevtools";
      version = "3.2.13";
      addonId = "extension@redux.devtools";
      url = "https://addons.mozilla.org/firefox/downloads/file/5434330/reduxdevtools-3.2.13.xpi";
      sha256 = "6cffff505cab41cae045eac8cf0ad1a37314d85fb49290f9e8ca1975ec67f5de";
      meta = with lib;
      {
        homepage = "https://github.com/reduxjs/redux-devtools";
        description = "DevTools for Redux with actions history, undo and replay.";
        license = licenses.mit;
        mozPermissions = [
          "notifications"
          "contextMenus"
          "tabs"
          "storage"
          "devtools"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "refined-github" = buildMozillaXpiAddon {
      pname = "refined-github";
      version = "26.12.27";
      addonId = "{a4c4eda4-fb84-4a84-b4a1-f7c1cbf2a1ad}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5479839/refined_github-26.12.27.xpi";
      sha256 = "e225cf56447f04756ea1815bdc01e87ae9929d43f43f5550ecd7be8be833a9d2";
      meta = with lib;
      {
        homepage = "https://github.com/refined-github/refined-github";
        description = "Simplifies the GitHub interface and adds many useful features.";
        license = licenses.mit;
        mozPermissions = [
          "storage"
          "scripting"
          "contextMenus"
          "activeTab"
          "alarms"
          "https://github.com/*"
          "https://gist.github.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "refined-saved-replies" = buildMozillaXpiAddon {
      pname = "refined-saved-replies";
      version = "0.5";
      addonId = "refined-saved-replies@joshuakgoldberg.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/4196051/refined_saved_replies-0.5.xpi";
      sha256 = "3d138dc371dd17cc85b8305a0afd39ee678c9588ef8bcc823e6010c74f332c61";
      meta = with lib;
      {
        description = "Adds a repository's .github/replies.yml to GitHub's Saved Replies feature.";
        license = licenses.mit;
        mozPermissions = [
          "https://github.com/*/*/issues/*"
          "https://github.com/*/*/pull/*"
        ];
        platforms = platforms.all;
      };
    };
    "remove-youtube-s-suggestions" = buildMozillaXpiAddon {
      pname = "remove-youtube-s-suggestions";
      version = "4.7.8";
      addonId = "{21f1ba12-47e1-4a9b-ad4e-3a0260bbeb26}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5477277/remove_youtube_s_suggestions-4.7.8.xpi";
      sha256 = "35f82623700d2cd7a6534d6d50d4301c76cd65121f5b2ad6717a8c027809c742";
      meta = with lib;
      {
        homepage = "https://lawrencehook.com/rys/";
        description = "Stop the YouTube rabbit hole. Customize YouTube's user interface to be less engaging.";
        license = licenses.mpl20;
        mozPermissions = [
          "storage"
          "alarms"
          "*://www.youtube.com/*"
          "*://m.youtube.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "return-youtube-dislikes" = buildMozillaXpiAddon {
      pname = "return-youtube-dislikes";
      version = "4.1.7";
      addonId = "{762f9885-5a13-4abd-9c77-433dcd38b8fd}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5222672/return_youtube_dislikes-4.1.7.xpi";
      sha256 = "ac52f0786bbf4e4a669009be0e2847c21c642e60cfe358c01a80057c52d507d6";
      meta = with lib;
      {
        description = "Returns ability to see dislike statistics on youtube";
        license = licenses.gpl3;
        mozPermissions = [
          "activeTab"
          "*://*.youtube.com/*"
          "storage"
          "*://returnyoutubedislikeapi.com/*"
          "identity"
        ];
        platforms = platforms.all;
      };
    };
    "rsf-censorship-detector" = buildMozillaXpiAddon {
      pname = "rsf-censorship-detector";
      version = "2.0.0";
      addonId = "collateral-freedom@rsf.org";
      url = "https://addons.mozilla.org/firefox/downloads/file/4148074/rsf_censorship_detector-2.0.0.xpi";
      sha256 = "d0b8acc119ad9a7540442535324c9ef6aed7f85a6511149058c504e6e0000135";
      meta = with lib;
      {
        homepage = "https://github.com/RSF-RWB/collateralfreedom";
        description = "Find access to blocked websites";
        license = licenses.gpl3;
        mozPermissions = [ "storage" "tabs" ];
        platforms = platforms.all;
      };
    };
    "rsshub-radar" = buildMozillaXpiAddon {
      pname = "rsshub-radar";
      version = "2.4.0";
      addonId = "i@diygod.me";
      url = "https://addons.mozilla.org/firefox/downloads/file/5267272/rsshub_radar-2.4.0.xpi";
      sha256 = "e68fba0b779443ef79eaa776d9424aa9fffaf0bec6c9c7cc7f546ba45dbf52ff";
      meta = with lib;
      {
        homepage = "https://github.com/DIYgod/RSSHub-Radar";
        description = "Easily find and subscribe to RSS and RSSHub.";
        mozPermissions = [ "tabs" "storage" "alarms" "<all_urls>" ];
        platforms = platforms.all;
      };
    };
    "rsspreview" = buildMozillaXpiAddon {
      pname = "rsspreview";
      version = "4.0";
      addonId = "{7799824a-30fe-4c67-8b3e-7094ea203c94}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4834803/rsspreview-4.0.xpi";
      sha256 = "b4cfc663158b0ab51483e6ceda8672ab4ec6c2e04e44dda49e2316629c1c33db";
      meta = with lib;
      {
        homepage = "https://github.com/aureliendavid/rsspreview";
        description = "Preview RSS feeds in-browser";
        license = licenses.mit;
        mozPermissions = [
          "<all_urls>"
          "webRequest"
          "webRequestBlocking"
          "storage"
          "tabs"
        ];
        platforms = platforms.all;
      };
    };
    "ruffle_rs" = buildMozillaXpiAddon {
      pname = "ruffle_rs";
      version = "0.8.0.65535";
      addonId = "{b5501fd1-7084-45c5-9aa6-567c2fcf5dc6}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5279201/ruffle_rs-0.8.0.65535.xpi";
      sha256 = "aa28a01343cbd32ede2c2c33f50f13af98362311045e315644d4299fd406017f";
      meta = with lib;
      {
        homepage = "https://ruffle.rs/";
        description = "Putting Flash back on the web.\n\nDesigned to be easy to use, this extension will seamlessly enable you to play flash content, with no extra configuration required!";
        license = licenses.mit;
        mozPermissions = [
          "storage"
          "scripting"
          "declarativeNetRequestWithHostAccess"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "rust-search-extension" = buildMozillaXpiAddon {
      pname = "rust-search-extension";
      version = "2.0.2";
      addonId = "{04188724-64d3-497b-a4fd-7caffe6eab29}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4435641/rust_search_extension-2.0.2.xpi";
      sha256 = "10f521001a9fd9c7b8c5f8133daa74de01a5db33fb283b6b472b49c183e8418c";
      meta = with lib;
      {
        homepage = "https://rust.extension.sh";
        description = "The ultimate search extension for Rust\n\nSearch std docs, crates, builtin attributes, official books, and error codes, etc in your address bar instantly.\nhttps://rust.extension.sh";
        license = licenses.mpl20;
        mozPermissions = [
          "storage"
          "unlimitedStorage"
          "*://docs.rs/*"
          "*://doc.rust-lang.org/*"
          "*://rust.extension.sh/update"
        ];
        platforms = platforms.all;
      };
    };
    "saka-key" = buildMozillaXpiAddon {
      pname = "saka-key";
      version = "1.26.3";
      addonId = "{46104586-98c3-407e-a349-290c9ff3594d}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3582006/saka_key-1.26.3.xpi";
      sha256 = "9ea95fcd919100928ad5ca0dccad3700d627c28be2f2132f2e247e14009a4696";
      meta = with lib;
      {
        homepage = "https://github.com/lusakasa/saka-key";
        description = "A keyboard interface to the web";
        license = licenses.mit;
        mozPermissions = [
          "tabs"
          "activeTab"
          "sessions"
          "storage"
          "unlimitedStorage"
          "<all_urls>"
          "clipboardRead"
          "downloads"
          "cookies"
        ];
        platforms = platforms.all;
      };
    };
    "salesforce-inspector-reloaded" = buildMozillaXpiAddon {
      pname = "salesforce-inspector-reloaded";
      version = "2.0.1";
      addonId = "salesforceinspector@reloaded";
      url = "https://addons.mozilla.org/firefox/downloads/file/5098177/salesforce_inspector_reloaded-2.0.1.xpi";
      sha256 = "aa9136a28eee907a02cb580e89491eb8ba9f38138ade67487fba8d37437a74cf";
      meta = with lib;
      {
        homepage = "https://tprouvot.github.io/Salesforce-Inspector-reloaded/";
        description = "Productivity tools for Salesforce administrators and developers to inspect data and metadata directly from the Salesforce UI.";
        license = licenses.mit;
        mozPermissions = [
          "https://*.salesforce.com/*"
          "https://*.salesforce-setup.com/*"
          "https://*.force.com/*"
          "https://*.cloudforce.com/*"
          "https://*.visualforce.com/*"
          "https://*.sfcrmapps.cn/*"
          "https://*.sfcrmproducts.cn/*"
          "https://*.salesforce.mil/*"
          "https://*.force.mil/*"
          "https://*.cloudforce.mil/*"
          "https://*.visualforce.mil/*"
          "https://*.crmforce.mil/*"
          "https://*.force.com.mcas.ms/*"
          "cookies"
          "storage"
          "unlimitedStorage"
          "https://*.visual.force.com/*"
          "https://*.vf.force.com/*"
          "https://*.lightning.force.com/*"
          "https://*.visual.force.mil/*"
          "https://*.vf.force.mil/*"
          "https://*.lightning.force.mil/*"
          "https://*.lightning.force.com.mcas.ms/*"
          "https://*.builder.salesforce-experience.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "save-all-images-webextension" = buildMozillaXpiAddon {
      pname = "save-all-images-webextension";
      version = "1.1.6";
      addonId = "{32af1358-428a-446d-873e-5f8eb5f2a72e}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5472967/save_all_images_webextension-1.1.6.xpi";
      sha256 = "53f5122f959fd7041daf2d60e510463c413602afa5e0fc7f94e3c4066fe8bdd7";
      meta = with lib;
      {
        homepage = "https://webextension.org/listing/save-images.html";
        description = "Easily save images with a wide range of customization features, such as file size, dimensions, and image type.";
        license = licenses.mpl20;
        mozPermissions = [
          "storage"
          "activeTab"
          "scripting"
          "notifications"
          "downloads"
          "unlimitedStorage"
          "declarativeNetRequestWithHostAccess"
        ];
        platforms = platforms.all;
      };
    };
    "save-my-chatbot" = buildMozillaXpiAddon {
      pname = "save-my-chatbot";
      version = "4.0.0";
      addonId = "savemyphind@hugocollin.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/4623758/save_my_phind-4.0.0.xpi";
      sha256 = "5348cab305a4540577be025e1b225e127bc841d3823932029deba531c5c1b73b";
      meta = with lib;
      {
        homepage = "https://save.hugocollin.com";
        description = "🚀 Download your ChatGPT, Claude, Perplexity and Phind conversations into markdown files!";
        license = {
          shortName = "all-rights-reserved";
          fullName = "All Rights Reserved";
          url = "https://en.wikipedia.org/wiki/All_rights_reserved";
          free = false;
        };
        mozPermissions = [
          "activeTab"
          "storage"
          "scripting"
          "contextMenus"
          "*://*.phind.com/*"
          "*://*.perplexity.ai/*"
          "*://google.com/search*"
          "*://chatgpt.com/*"
          "*://*.claude.ai/*"
          "*://*.google.com/search*"
        ];
        platforms = platforms.all;
      };
    };
    "save-page-we" = buildMozillaXpiAddon {
      pname = "save-page-we";
      version = "28.11";
      addonId = "savepage-we@DW-dev";
      url = "https://addons.mozilla.org/firefox/downloads/file/4091842/save_page_we-28.11.xpi";
      sha256 = "26f9504711fa44014f8cb57053d0900153b446e62308ccf1f3d989c287771cfd";
      meta = with lib;
      {
        description = "Save a complete web page (as currently displayed) as a single HTML file that can be opened in any browser. Save a single page, multiple selected pages or a list of page URLs. Automate saving from command line.";
        license = licenses.gpl2;
        mozPermissions = [
          "http://*/*"
          "https://*/*"
          "file:///*"
          "tabs"
          "webNavigation"
          "webRequest"
          "webRequestBlocking"
          "downloads"
          "contextMenus"
          "notifications"
          "storage"
        ];
        platforms = platforms.all;
      };
    };
    "scots-language-pack" = buildMozillaXpiAddon {
      pname = "scots-language-pack";
      version = "162.0.20261224.190828";
      addonId = "langpack-sco@firefox.mozilla.org";
      url = "https://addons.mozilla.org/firefox/downloads/file/5465093/scots_language_pack-162.0.20261224.190828.xpi";
      sha256 = "c998fe6bc2feb3bb6e9a7103bc3844bf797b145cd5bacd8a11c2559e089bb608";
      meta = with lib;
      {
        description = "Firefox Language Pack for Scots (sco)";
        license = licenses.mpl20;
        mozPermissions = [];
        platforms = platforms.all;
      };
    };
    "screenshot-capture-annotate" = buildMozillaXpiAddon {
      pname = "screenshot-capture-annotate";
      version = "4.3.7.21";
      addonId = "jid0-GXjLLfbCoAx0LcltEdFrEkQdQPI@jetpack";
      url = "https://addons.mozilla.org/firefox/downloads/file/4623093/screenshot_capture_annotate-4.3.7.21.xpi";
      sha256 = "2058c38ad5816dcf0b4f6958e2787ffcd2280f640c359a03a2fc6b40649af226";
      meta = with lib;
      {
        homepage = "https://www.awesomescreenshot.com";
        description = "Full page screen capture and screen recorder 2 in 1. Share screencast video instantly.";
        license = licenses.mpl20;
        mozPermissions = [
          "activeTab"
          "tabs"
          "downloads"
          "<all_urls>"
          "storage"
          "unlimitedStorage"
          "clipboardWrite"
          "cookies"
          "http://*/*"
          "https://*/*"
        ];
        platforms = platforms.all;
      };
    };
    "scriptcat" = buildMozillaXpiAddon {
      pname = "scriptcat";
      version = "1.5.3";
      addonId = "{8e515334-52b5-4cc5-b4e8-675d50af677d}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5491581/scriptcat-1.5.3.xpi";
      sha256 = "e0dde545778702022636f382ee35ed7e4044b406d320344072272cab864a75ea";
      meta = with lib;
      {
        homepage = "https://docs.scriptcat.org/";
        description = "Everything can be scripted, allowing your browser to do more!";
        license = licenses.gpl3;
        mozPermissions = [
          "tabs"
          "alarms"
          "storage"
          "cookies"
          "scripting"
          "downloads"
          "activeTab"
          "webRequest"
          "contextMenus"
          "webNavigation"
          "notifications"
          "clipboardWrite"
          "unlimitedStorage"
          "declarativeNetRequest"
        ];
        platforms = platforms.all;
      };
    };
    "scroll_anywhere" = buildMozillaXpiAddon {
      pname = "scroll_anywhere";
      version = "9.2";
      addonId = "juraj.masiar@gmail.com_ScrollAnywhere";
      url = "https://addons.mozilla.org/firefox/downloads/file/3938344/scroll_anywhere-9.2.xpi";
      sha256 = "614a7a13baad91a4015347ede83b66ae3e182679932cfc4ccd8fa5604ab38e91";
      meta = with lib;
      {
        homepage = "https://fastaddons.com/";
        description = "Scroll page without touching scroll-bar! \nPress Middle (Right / Left) mouse button anywhere on the page to scroll just like with scrollbar.\n\nFeatures also:\n- \"grab and drag\" scrolling\n- customizable scrollbars!\n- the Momentum auto-scroll";
        license = {
          shortName = "scroll-anywhere";
          fullName = "Scroll Anywhere License";
          url = "https://github.com/fastaddons/ScrollAnywhere/blob/master/LICENSE";
          free = false;
        };
        mozPermissions = [ "alarms" "storage" "activeTab" "<all_urls>" ];
        platforms = platforms.all;
      };
    };
    "search-by-image" = buildMozillaXpiAddon {
      pname = "search-by-image";
      version = "8.5.3";
      addonId = "{2e5ff8c8-32fe-46d0-9fc8-6b8986621f3c}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4840197/search_by_image-8.5.3.xpi";
      sha256 = "ba604478b50f5c46e13011ea7e3e2906abc7b1b72cb7e87b02c4fbdefa64ae37";
      meta = with lib;
      {
        homepage = "https://github.com/dessant/search-by-image#readme";
        description = "A powerful reverse image search tool, with support for various search engines, such as Google, Bing, Yandex, Baidu and TinEye.";
        license = licenses.gpl3;
        mozPermissions = [
          "alarms"
          "contextMenus"
          "storage"
          "unlimitedStorage"
          "tabs"
          "activeTab"
          "notifications"
          "webRequest"
          "webRequestBlocking"
          "<all_urls>"
          "scripting"
          "http://*/*"
          "https://*/*"
          "file:///*"
        ];
        platforms = platforms.all;
      };
    };
    "search-engines-helper" = buildMozillaXpiAddon {
      pname = "search-engines-helper";
      version = "3.5.2";
      addonId = "{65a2d764-7358-455b-930d-5afa86fb5ed0}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5164015/search_engines_helper-3.5.2.xpi";
      sha256 = "2077359cd210d8b1fec80736fe78b6b51ec2d48552eb306b8444483c3e6eabb9";
      meta = with lib;
      {
        homepage = "https://github.com/soufianesakhi/firefox-search-engines-helper";
        description = "Add a custom search engine and export/import all the search urls and icon urls for all search engines added to Firefox.";
        license = licenses.mit;
        mozPermissions = [
          "contextMenus"
          "activeTab"
          "notifications"
          "search"
        ];
        platforms = platforms.all;
      };
    };
    "semantic-scholar" = buildMozillaXpiAddon {
      pname = "semantic-scholar";
      version = "0.3.9";
      addonId = "{881084f6-35f8-44c0-b249-15646548bdbf}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3669467/semantic_scholar-0.3.9.xpi";
      sha256 = "9f18f79117bddf77889c5a049bc835e6ed2fcaf0bfcf2ebbaee15585a7d9f6bf";
      meta = with lib;
      {
        homepage = "https://www.semanticscholar.org";
        description = "Quickly view research papers and search results on Semantic Scholar, the free, AI-powered academic search engine from the Allen Institute for AI (AI2).";
        license = {
          shortName = "allrightsreserved";
          fullName = "All Rights Reserved";
          url = "https://en.wikipedia.org/w/index.php?title=All_rights_reserved&oldid=1101263186";
          free = false;
        };
        mozPermissions = [ "activeTab" ];
        platforms = platforms.all;
      };
    };
    "session-sync" = buildMozillaXpiAddon {
      pname = "session-sync";
      version = "3.3.1";
      addonId = "session-sync@gabrielivanica.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/4849522/session_sync-3.3.1.xpi";
      sha256 = "ddf2eb2f7b9f04614bd98cde3c84405bf18045252e1f984d0ab30d558fb232a7";
      meta = with lib;
      {
        homepage = "https://github.com/ReDEnergy/SessionSync";
        description = "Save sessions as bookmarks and access them across devices.\nAdvanced Session Manager: edit, save, change, restore.\nIt can also be your best Bookmark Manager";
        license = licenses.mpl20;
        mozPermissions = [
          "storage"
          "bookmarks"
          "tabs"
          "clipboardWrite"
          "unlimitedStorage"
          "cookies"
          "contextualIdentities"
          "tabGroups"
        ];
        platforms = platforms.all;
      };
    };
    "shaarli" = buildMozillaXpiAddon {
      pname = "shaarli";
      version = "2.2.2";
      addonId = "shaarli@imirhil.fr";
      url = "https://addons.mozilla.org/firefox/downloads/file/4733192/shaarli-2.2.2.xpi";
      sha256 = "6844bfcc3a116f41a74b4012e0a2458e569c9adec584bef7cebf69331938899f";
      meta = with lib;
      {
        description = "Cette extension remplace le bookmarklet officiel et intègre un bouton « Shaarli » dans la barre des modules.";
        license = licenses.gpl3;
        mozPermissions = [ "tabs" "storage" ];
        platforms = platforms.all;
      };
    };
    "shinigami-eyes" = buildMozillaXpiAddon {
      pname = "shinigami-eyes";
      version = "1.0.37";
      addonId = "shinigamieyes@shinigamieyes";
      url = "https://addons.mozilla.org/firefox/downloads/file/4362425/shinigami_eyes-1.0.37.xpi";
      sha256 = "e6a7f9833a1c3aa482ebad33388506aac953cff422cee27a46b1511e052f337c";
      meta = with lib;
      {
        homepage = "https://shinigami-eyes.github.io/";
        description = "Highlights transphobic/anti-LGBT and trans-friendly subreddits/facebook pages/groups with different colors.\n\nSupports Reddit, Twitter, Facebook, Tumblr, Medium, YouTube, Wikipedia, search engine results and all sites with Disqus comments.";
        license = licenses.mit;
        mozPermissions = [
          "contextMenus"
          "storage"
          "*://*/*"
          "*://*.facebook.com/*"
          "*://*.youtube.com/*"
          "*://*.reddit.com/*"
          "*://*.twitter.com/*"
          "*://*.x.com/*"
          "*://*.medium.com/*"
          "*://disqus.com/*"
          "*://tumblr.com/*"
          "*://www.tumblr.com/*"
          "*://*.wikipedia.org/*"
          "*://*.rationalwiki.org/*"
          "*://*.bsky.app/*"
          "*://anarchism.space/*"
          "*://aus.social/*"
          "*://c.im/*"
          "*://chaos.social/*"
          "*://eightpoint.app/*"
          "*://eldritch.cafe/*"
          "*://fosstodon.org/*"
          "*://hachyderm.io/*"
          "*://infosec.exchange/*"
          "*://kolektiva.social/*"
          "*://mas.to/*"
          "*://masto.ai/*"
          "*://chaosfem.tw/*"
          "*://mastodon.art/*"
          "*://mastodon.cloud/*"
          "*://mastodon.green/*"
          "*://mastodon.ie/*"
          "*://mastodon.nz/*"
          "*://mastodon.online/*"
          "*://mastodon.scot/*"
          "*://mastodon.social/*"
          "*://mastodon.world/*"
          "*://mastodon.xyz/*"
          "*://mastodonapp.uk/*"
          "*://meow.social/*"
          "*://mstdn.ca/*"
          "*://mstdn.jp/*"
          "*://mstdn.social/*"
          "*://octodon.social/*"
          "*://ohai.social/*"
          "*://pixelfed.social/*"
          "*://queer.party/*"
          "*://sfba.social/*"
          "*://social.transsafety.network/*"
          "*://tech.lgbt/*"
          "*://techhub.social/*"
          "*://toot.cat/*"
          "*://toot.community/*"
          "*://toot.wales/*"
          "*://vulpine.club/*"
          "*://wandering.shop/*"
          "*://lgbtqia.space/*"
          "*://*.threads.net/*"
          "*://duckduckgo.com/*"
          "*://*.bing.com/*"
          "*://*.google.ar/*"
          "*://*.google.at/*"
          "*://*.google.be/*"
          "*://*.google.ca/*"
          "*://*.google.ch/*"
          "*://*.google.co.uk/*"
          "*://*.google.com/*"
          "*://*.google.de/*"
          "*://*.google.dk/*"
          "*://*.google.es/*"
          "*://*.google.fi/*"
          "*://*.google.fr/*"
          "*://*.google.is/*"
          "*://*.google.it/*"
          "*://*.google.no/*"
          "*://*.google.pt/*"
          "*://*.google.se/*"
          "https://x.com/*"
          "https://twitter.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "shiori" = buildMozillaXpiAddon {
      pname = "shiori";
      version = "1.8.0.1";
      addonId = "{c6e8bd66-ebb4-4b63-bd29-5ef59c795903}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4588202/shiori_ext-1.8.0.1.xpi";
      sha256 = "0ad6fc8d97ac2b587daf354f8c80e024f2f97e4a92b67c08ff40399416ef3de7";
      meta = with lib;
      {
        homepage = "https://github.com/go-shiori/shiori-web-ext";
        description = "Web extension for Shiori, a simple bookmark manager.\nSource code: https://github.com/go-shiori/shiori, https://github.com/go-shiori/shiori-web-ext";
        license = licenses.mit;
        mozPermissions = [
          "tabs"
          "storage"
          "bookmarks"
          "scripting"
          "activeTab"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "shortkeys" = buildMozillaXpiAddon {
      pname = "shortkeys";
      version = "5.1.0";
      addonId = "Shortkeys@Shortkeys.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5149482/shortkeys-5.1.0.xpi";
      sha256 = "436a712123f6e6d0ceb48181a584abeda19e00237d0e56639923e6584ce08a06";
      meta = with lib;
      {
        homepage = "https://shortkeys.app";
        description = "Create custom keyboard shortcuts for your browser: 125+ built-in actions, macros, shortcut packs, command palette, cloud sync, and more.";
        license = licenses.mit;
        mozPermissions = [
          "downloads"
          "storage"
          "tabs"
          "clipboardWrite"
          "browsingData"
          "bookmarks"
          "sessions"
          "management"
          "scripting"
          "notifications"
          "activeTab"
          "<all_urls>"
          "file:///*"
        ];
        platforms = platforms.all;
      };
    };
    "side-view" = buildMozillaXpiAddon {
      pname = "side-view";
      version = "0.6.6956";
      addonId = "side-view@mozilla.org";
      url = "https://addons.mozilla.org/firefox/downloads/file/4371246/side_view-0.6.6956.xpi";
      sha256 = "66ee4813570c1f98a661523f99426b1a36e9dcff9b395a7183e182cf1b4a4ef7";
      meta = with lib;
      {
        homepage = "https://github.com/mozilla/side-view/";
        description = "Open a mobile view of a page in the sidebar";
        license = licenses.mpl20;
        mozPermissions = [
          "activeTab"
          "tabs"
          "<all_urls>"
          "storage"
          "contextMenus"
          "webRequest"
          "webRequestBlocking"
          "bookmarks"
          "management"
        ];
        platforms = platforms.all;
      };
    };
    "sidebery" = buildMozillaXpiAddon {
      pname = "sidebery";
      version = "5.7.0";
      addonId = "{3c078156-979c-498b-8990-85f7987dd929}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5326602/sidebery-5.7.0.xpi";
      sha256 = "a06f234d80eb7fde584b148ae084f8aea84f1655d46cbba34271c13f10f44fa5";
      meta = with lib;
      {
        homepage = "https://github.com/mbnuqw/sidebery";
        description = "Vertical tabs tree and bookmarks in sidebar with advanced containers configuration, grouping and many other features.";
        license = licenses.mit;
        mozPermissions = [
          "activeTab"
          "tabs"
          "publicSuffix"
          "contextualIdentities"
          "cookies"
          "storage"
          "unlimitedStorage"
          "sessions"
          "menus"
          "menus.overrideContext"
          "search"
          "theme"
          "identity"
        ];
        platforms = platforms.all;
      };
    };
    "simple-dark-vlasak" = buildMozillaXpiAddon {
      pname = "simple-dark-vlasak";
      version = "3.0";
      addonId = "{02be1381-a3d9-460c-b209-5b39b42e2b30}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4041660/simple_dark_vlasak-3.0.xpi";
      sha256 = "050b392afd274003cb33d36eb625e98dc63e6a16fdfb9600d56e184d637af753";
      meta = with lib;
      {
        description = "A simple dark high contrast theme with a tone of cyan.";
        license = licenses.cc-by-30;
        mozPermissions = [];
        platforms = platforms.all;
      };
    };
    "simple-modify-header" = buildMozillaXpiAddon {
      pname = "simple-modify-header";
      version = "1.9.0";
      addonId = "{f6ca2dfb-43a6-4334-9fad-8d5a71a1fe67}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4319544/simple_modify_header-1.9.0.xpi";
      sha256 = "c5e26164478c0c71a7a3b61e8e36fa05710fe13911ca08ddbd4eed70968944c2";
      meta = with lib;
      {
        homepage = "https://github.com/didierfred/SimpleModifyHeaders/tree/v1.8.1";
        description = "The extension rewrite the header (request or response)  based on a rules table. It 's possible to add, modify or remove header fields for a choosen url pattern. It's possible to import/export the configuration";
        license = licenses.mpl20;
        mozPermissions = [
          "storage"
          "webRequest"
          "webRequestBlocking"
          "<all_urls>"
          "tabs"
        ];
        platforms = platforms.all;
      };
    };
    "simple-tab-groups" = buildMozillaXpiAddon {
      pname = "simple-tab-groups";
      version = "5.3.2";
      addonId = "simple-tab-groups@drive4ik";
      url = "https://addons.mozilla.org/firefox/downloads/file/4469818/simple_tab_groups-5.3.2.xpi";
      sha256 = "efebf6a9f73a1747044624ddbad7a78fd90ffccdb34a426cf6bb555eda307c49";
      meta = with lib;
      {
        homepage = "https://github.com/drive4ik/simple-tab-groups";
        description = "Create, modify, and quickly change tab groups";
        license = licenses.mpl20;
        mozPermissions = [
          "tabs"
          "tabHide"
          "notifications"
          "menus"
          "contextualIdentities"
          "cookies"
          "sessions"
          "downloads"
          "management"
          "webRequest"
          "webRequestBlocking"
          "<all_urls>"
          "storage"
          "unlimitedStorage"
        ];
        platforms = platforms.all;
      };
    };
    "simple-translate" = buildMozillaXpiAddon {
      pname = "simple-translate";
      version = "3.1.0";
      addonId = "simple-translate@sienori";
      url = "https://addons.mozilla.org/firefox/downloads/file/4979122/simple_translate-3.1.0.xpi";
      sha256 = "c27591eae7363fb0635f21277ac4e0bc5709e6cff299d33bec4de8106c298951";
      meta = with lib;
      {
        homepage = "https://simple-translate.sienori.com";
        description = "Quickly translate selected or typed text on web pages. Supports Google Translate and DeepL API.";
        license = licenses.mpl20;
        mozPermissions = [
          "storage"
          "contextMenus"
          "http://*/*"
          "https://*/*"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "simplelogin" = buildMozillaXpiAddon {
      pname = "simplelogin";
      version = "3.0.7";
      addonId = "addon@simplelogin";
      url = "https://addons.mozilla.org/firefox/downloads/file/4458602/simplelogin-3.0.7.xpi";
      sha256 = "8e91d0b7e2bc76746818dd8cc533ea525b9c3cfd433fba52da4766a83f579ded";
      meta = with lib;
      {
        homepage = "https://simplelogin.io";
        description = "Create a different email for each website to hide your real email. Guard your inbox against spams, phishing. Protect your privacy.";
        license = licenses.mit;
        mozPermissions = [
          "activeTab"
          "storage"
          "contextMenus"
          "scripting"
          "tabs"
          "http://*/*"
          "https://*/*"
        ];
        platforms = platforms.all;
      };
    };
    "simplifygmail" = buildMozillaXpiAddon {
      pname = "simplifygmail";
      version = "3.8.2";
      addonId = "{a4c1064c-95dd-47a7-9b02-bb30213b7b29}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5487154/simplifygmail-3.8.2.xpi";
      sha256 = "a3c9702f27d54c6ea50ec3b0246e287c2967e36f12ae4ef37c6c1272652e9e42";
      meta = with lib;
      {
        homepage = "https://simpl.fyi";
        description = "Your time and attention matter -- Simplify Gmail enhances Gmail to boost productivity, strengthen privacy, and reduce stress. From the co-founder of Google Inbox.";
        license = {
          shortName = "simplifygmail";
          fullName = "Terms of Service for Simplify Gmail";
          url = "https://simpl.fyi/terms";
          free = false;
        };
        mozPermissions = [
          "storage"
          "declarativeNetRequestWithHostAccess"
          "identity"
          "https://mail.google.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "single-file" = buildMozillaXpiAddon {
      pname = "single-file";
      version = "1.52.0";
      addonId = "{531906d3-e22f-4a6c-a102-8057b88a1a63}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5498642/single_file-1.52.0.xpi";
      sha256 = "1087a0dd3acf26650ccd1c66ec96625afa9843f76fb9e669690e745af3d1bfdb";
      meta = with lib;
      {
        homepage = "https://www.getsinglefile.com";
        description = "Save an entire web page—including images and styling—as a single HTML file.";
        license = licenses.agpl3Plus;
        mozPermissions = [
          "identity"
          "menus"
          "downloads"
          "storage"
          "tabs"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "skip-redirect" = buildMozillaXpiAddon {
      pname = "skip-redirect";
      version = "3.0.2";
      addonId = "skipredirect@sblask";
      url = "https://addons.mozilla.org/firefox/downloads/file/4968151/skip_redirect-3.0.2.xpi";
      sha256 = "1ed9c4ca15fced2963dc001d95c4745eed9a1c5bb9d76d70a3140dbd5715b9d7";
      meta = with lib;
      {
        description = "Some web pages use intermediary pages before redirecting to a final page. This add-on tries to extract the final url from the intermediary url and goes there straight away if successful.";
        license = licenses.mit;
        mozPermissions = [
          "alarms"
          "clipboardWrite"
          "contextMenus"
          "notifications"
          "storage"
          "webRequest"
          "webRequestBlocking"
        ];
        platforms = platforms.all;
      };
    };
    "smart-referer" = buildMozillaXpiAddon {
      pname = "smart-referer";
      version = "0.2.15";
      addonId = "smart-referer@meh.paranoid.pk";
      url = "https://addons.mozilla.org/firefox/downloads/file/3470999/smart_referer-0.2.15.xpi";
      sha256 = "4751ab905c4d9d13b1f21c9fc179efed7d248e3476effb5b393268b46855bf1a";
      meta = with lib;
      {
        homepage = "https://gitlab.com/smart-referer/smart-referer";
        description = "Improve your privacy by limiting Referer information leak!\n\nPlease note that this extension has been largely superseded by better browser defaults for websites using HTTPS (almost all) and is not maintained anymore.";
        license = licenses.wtfpl;
        mozPermissions = [
          "menus"
          "storage"
          "theme"
          "webRequest"
          "webRequestBlocking"
          "*://*/*"
        ];
        platforms = platforms.all;
      };
    };
    "smartproxy" = buildMozillaXpiAddon {
      pname = "smartproxy";
      version = "2.6";
      addonId = "smartproxy@salarcode.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5508096/smartproxy-2.6.xpi";
      sha256 = "12b8fe640477f4f942baec7cf43f73b897e0861b21d9ad5e7faf6cefa49350ec";
      meta = with lib;
      {
        homepage = "https://github.com/salarcode/SmartProxy";
        description = "SmartProxy is a smart automatic proxy switcher that will automatically enable/disable proxy for the sites you visit, based on customizable rules.";
        license = licenses.gpl3;
        mozPermissions = [
          "<all_urls>"
          "activeTab"
          "tabs"
          "webNavigation"
          "proxy"
          "webRequest"
          "webRequestBlocking"
          "storage"
          "unlimitedStorage"
          "notifications"
          "dns"
        ];
        platforms = platforms.all;
      };
    };
    "snoozetabs" = buildMozillaXpiAddon {
      pname = "snoozetabs";
      version = "1.1.2resigned1";
      addonId = "snoozetabs@mozilla.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/4271788/snoozetabs-1.1.2resigned1.xpi";
      sha256 = "1fe70147bb741f06c2ab9b2fbc5c1bff752703c4f9086b0edf83af673afa4b8c";
      meta = with lib;
      {
        homepage = "https://github.com/bwinton/SnoozeTabs#readme";
        description = "Snooze Tabs help you focus your attention online, whether you want to remove distractions for now or save something for later. Hit the snooze icon to dismiss tabs you don’t want now, and set an alarm to bring them back when you need them.";
        license = licenses.mpl20;
        mozPermissions = [
          "alarms"
          "bookmarks"
          "contextMenus"
          "notifications"
          "storage"
          "tabs"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "snowflake" = buildMozillaXpiAddon {
      pname = "snowflake";
      version = "0.10.3";
      addonId = "{b11bea1f-a888-4332-8d8a-cec2be7d24b9}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5302147/torproject_snowflake-0.10.3.xpi";
      sha256 = "6ff89738e88b02f9789bec1a34a54d9be7fba8ee348c8244b35969b31cdd23f7";
      meta = with lib;
      {
        homepage = "https://snowflake.torproject.org/";
        description = "Help people in censored countries access the Internet without restrictions. Once you install and enable the extension, wait for the snowflake icon to turn green, this means a censored user is connecting through your extension to access the Internet!";
        license = licenses.bsd3;
        mozPermissions = [ "storage" ];
        platforms = platforms.all;
      };
    };
    "solarize-fox" = buildMozillaXpiAddon {
      pname = "solarize-fox";
      version = "2.3.6";
      addonId = "{467c0f66-2faa-4636-93bb-9a5eda23389f}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3517030/solarize_fox-2.3.6.xpi";
      sha256 = "497aed33672e2ef81ec66c39d9907ae08237b27d9c4c76d5cdf65a1e28342b3d";
      meta = with lib;
      {
        description = "Relax for your eyes.\nSidebar and new tab included.";
        license = licenses.cc-by-sa-30;
        mozPermissions = [];
        platforms = platforms.all;
      };
    };
    "solarized-light" = buildMozillaXpiAddon {
      pname = "solarized-light";
      version = "2.0";
      addonId = "{71864fba-a0ac-47f5-a514-e5f3378b9c12}";
      url = "https://addons.mozilla.org/firefox/downloads/file/2765354/solarized_light-2.0.xpi";
      sha256 = "3462da8a4a39ae1c93b9a0a5172f8690d2dd66baa856f240862d5943cad49c67";
      meta = with lib;
      {
        description = "Uh-oh!   Looks like somebody left Firefox out in the sun.\n\nCredit to Ethan Schoonover for the color scheme.\n\nhttp://ethanschoonover.com/solarized";
        license = {
          shortName = "all-rights-reserved";
          fullName = "All Rights Reserved";
          url = "https://en.wikipedia.org/wiki/All_rights_reserved";
          free = false;
        };
        mozPermissions = [];
        platforms = platforms.all;
      };
    };
    "solarized_fox" = buildMozillaXpiAddon {
      pname = "solarized_fox";
      version = "3.0";
      addonId = "{059437b3-6db8-4703-a620-624be085a10c}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3924784/solarized_fox-3.0.xpi";
      sha256 = "79ccb6f0d773fc3e10e249c16db0a20e03d96ae34913261d8aad2c4e40fa7f01";
      meta = with lib;
      {
        description = "Solarized Dark theme, using blue backgrounds with yellow highlights";
        license = licenses.cc-by-30;
        mozPermissions = [];
        platforms = platforms.all;
      };
    };
    "sonarr-radarr-lidarr-search" = buildMozillaXpiAddon {
      pname = "sonarr-radarr-lidarr-search";
      version = "3.4.0.0";
      addonId = "sonarr-radarr-lidarr-autosearch@robgreen.me";
      url = "https://addons.mozilla.org/firefox/downloads/file/5494411/sonarr_radarr_lidarr_search-3.4.0.0.xpi";
      sha256 = "ad2c0a3d75c105b3a333c01ba2ba9daafb5d566d45467c514ec3281f973239c6";
      meta = with lib;
      {
        homepage = "https://arrsearch.app";
        description = "Exposes a context menu that enables direct searching for tv shows, movies or artists in Sonarr, Radarr &amp; Lidarr.\n\nSee description for a list of integrated sites.";
        license = licenses.mpl20;
        mozPermissions = [
          "*://*.allocine.fr/*"
          "*://*.betaseries.com/*"
          "*://*.imdb.com/*"
          "*://*.iptorrents.com/*"
          "*://*.iptorrents.net/*"
          "*://*.iptorrents.me/*"
          "*://*.iptorrents.eu/*"
          "*://*.iptorrents.ru/*"
          "*://*.last.fm/*"
          "*://*.letterboxd.com/*"
          "*://*.metacritic.com/*"
          "*://*.musicbrainz.org/*"
          "*://*.myanimelist.net/*"
          "*://*.primevideo.com/*"
          "*://*.rateyourmusic.com/*"
          "*://*.rottentomatoes.com/*"
          "*://*.senscritique.com/*"
          "*://*.simkl.com/*"
          "*://*.themoviedb.org/*"
          "*://*.thetvdb.com/*"
          "*://*.trakt.tv/*"
          "*://*.pogdesign.co.uk/*"
          "*://*.tvmaze.com/*"
          "*://*.wikipedia.org/*"
          "*://*.orpheus.network/*"
          "*://*.nzbplanet.net/*"
          "storage"
          "activeTab"
          "tabs"
          "contextMenus"
        ];
        platforms = platforms.all;
      };
    };
    "sourcegraph" = buildMozillaXpiAddon {
      pname = "sourcegraph";
      version = "26.11.18.1224";
      addonId = "sourcegraph-for-firefox@sourcegraph.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5271547/sourcegraph_for_firefox-26.11.18.1224.xpi";
      sha256 = "2216ca235a460aa7a640844f7ae0abb25b879ef8371cbb3af536486416e6c4d5";
      meta = with lib;
      {
        description = "Adds code intelligence to GitHub, GitLab, Bitbucket Server, and Phabricator: hovers, definitions, references. Supports 20+ languages.";
        mozPermissions = [
          "activeTab"
          "storage"
          "contextMenus"
          "https://github.com/*"
          "https://sourcegraph.com/*"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "sponsorblock" = buildMozillaXpiAddon {
      pname = "sponsorblock";
      version = "6.1.7";
      addonId = "sponsorBlocker@ajay.app";
      url = "https://addons.mozilla.org/firefox/downloads/file/4897574/sponsorblock-6.1.7.xpi";
      sha256 = "0d50e1632c6f15ee15a543e670e1c572974605a5c02622916e08e026803df83f";
      meta = with lib;
      {
        homepage = "https://sponsor.ajay.app";
        description = "Easily skip YouTube video sponsors. When you visit a YouTube video, the extension will check the database for reported sponsors and automatically skip known sponsors. You can also report sponsors in videos. Other browsers: https://sponsor.ajay.app";
        license = licenses.lgpl3;
        mozPermissions = [
          "storage"
          "scripting"
          "unlimitedStorage"
          "https://sponsor.ajay.app/*"
          "https://*.youtube.com/*"
          "https://www.youtube-nocookie.com/embed/*"
        ];
        platforms = platforms.all;
      };
    };
    "spoof-timezone" = buildMozillaXpiAddon {
      pname = "spoof-timezone";
      version = "0.5.0";
      addonId = "{55f61747-c3d3-4425-97f9-dfc19a0be23c}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4876646/spoof_timezone-0.5.0.xpi";
      sha256 = "542422365981287388c243ab60c4ac3b62df6713a8c00761fdff9fc06f70ba6f";
      meta = with lib;
      {
        homepage = "https://add0n.com/spoof-timezone.html";
        description = "This extension alters browser timezone to a random or user-defined value.";
        license = licenses.mpl20;
        mozPermissions = [
          "storage"
          "scripting"
          "webNavigation"
          "contextMenus"
          "notifications"
        ];
        platforms = platforms.all;
      };
    };
    "startpage-private-search" = buildMozillaXpiAddon {
      pname = "startpage-private-search";
      version = "2.1.4";
      addonId = "{20fc2e06-e3e4-4b2b-812b-ab431220cada}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5388614/startpage_private_search-2.1.4.xpi";
      sha256 = "1feefdc42c8e33a142d25a050a0a608d8a74d97789ad26454b10c0d141ae69a9";
      meta = with lib;
      {
        description = "This extension protects users from being tracked while allowing them to search the web in complete private mode.";
        license = licenses.gpl3;
        mozPermissions = [
          "search"
          "storage"
          "webRequest"
          "webRequestBlocking"
          "https://*.startpage.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "statshunters" = buildMozillaXpiAddon {
      pname = "statshunters";
      version = "3.4.7";
      addonId = "browserextension@statshunters.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5436854/statshunters-3.4.7.xpi";
      sha256 = "4e7bcfaa754f58992d69f1108788c9cc34e30e198c24d66abee8121c165b74fd";
      meta = with lib;
      {
        homepage = "https://www.statshunters.com";
        description = "Show tiles on Strava, Komoot, Brouter, RWGPS, Garmin and Mapy.cz route builder";
        license = licenses.mpl20;
        mozPermissions = [
          "storage"
          "https://www.strava.com/maps/*"
          "https://www.strava.com/routes/*/edit*"
          "https://www.komoot.com/*"
          "https://www.komoot.nl/*"
          "https://www.komoot.es/*"
          "https://www.komoot.it/*"
          "https://www.komoot.fr/*"
          "https://www.komoot.de/*"
          "http://brouter.de/brouter-web/*"
          "http://www.brouter.de/brouter-web/*"
          "https://brouter.de/brouter-web/*"
          "https://www.brouter.de/brouter-web/*"
          "https://brouter.m11n.de/*"
          "https://bikerouter.de/*"
          "https://brouter.damsy.net/*"
          "https://*.outdooractive.com/*/routeplanner*"
          "https://ridewithgps.com/*"
          "https://connect.garmin.com/modern/*"
          "https://connect.garmin.com/modern/course/create*"
          "https://connect.garmin.com/modern/course/*"
          "https://connect.garmin.com/app/*"
          "https://connect.garmin.com/app/course/create*"
          "https://connect.garmin.com/app/course/*"
          "https://cycle.travel/map"
          "https://*.mapy.cz/*"
          "https://*.mapy.com/*"
          "https://web.dev.locusmap.app/*"
          "https://web.locusmap.app/*"
          "https://dashboard.hammerhead.io/*"
          "https://dynamic.watch/*/plan*"
          "https://dynamic.watch/plan/*"
          "https://dynamic.watch/plan"
          "https://mapa-turystyczna.pl/*"
          "https://alltrails.com/explore/map/*"
          "https://www.alltrails.com/explore/map/*"
          "https://www.alltrails.com/*/explore/map/*"
          "https://www.alltrails.com/explore/*"
          "https://www.alltrails.com/members/*"
          "https://openrunner.com/*"
          "https://www.openrunner.com/*"
          "https://gpx.studio/*"
          "https://veloplanner.com/*"
          "https://gaiagps.com/map/*"
          "https://www.gaiagps.com/map/*"
          "https://www.plotaroute.com/routeplanner"
          "https://trailmap.fi/*"
          "https://web.trailmap.fi/*"
          "https://trailmap.guide/*"
          "https://web.trailmap.guide/*"
          "https://judise.nl/*"
          "https://www.judise.nl/*"
          "https://applepicycle.com/*"
          "https://www.applepicycle.com/*"
          "https://geovelo.app/*"
          "https://www.geovelo.app/*"
          "https://dev.geovelo.app/*"
          "https://tempelo.app/*"
          "https://review.tempelo.app/*"
        ];
        platforms = platforms.all;
      };
    };
    "steam-database" = buildMozillaXpiAddon {
      pname = "steam-database";
      version = "4.39";
      addonId = "firefox-extension@steamdb.info";
      url = "https://addons.mozilla.org/firefox/downloads/file/5365830/steam_database-4.39.xpi";
      sha256 = "7325f043584f3b180d290c060416c3614ddb9487fc5a65c1363fd38c5d88cad0";
      meta = with lib;
      {
        homepage = "https://steamdb.info/";
        description = "Adds SteamDB links and new features on the Steam store and community. View lowest game prices and stats.";
        license = licenses.bsd3;
        mozPermissions = [
          "storage"
          "https://steamdb.info/*"
          "https://store.steampowered.com/*"
          "https://steamcommunity.com/*"
          "https://store.steampowered.com/app/*"
          "https://store.steampowered.com/news/app/*"
          "https://store.steampowered.com/account/licenses*"
          "https://store.steampowered.com/account/registerkey*"
          "https://store.steampowered.com/sub/*"
          "https://store.steampowered.com/bundle/*"
          "https://store.steampowered.com/widget/*"
          "https://store.steampowered.com/app/*/agecheck"
          "https://store.steampowered.com/agecheck/*"
          "https://store.steampowered.com/explore*"
          "https://steamcommunity.com/app/*"
          "https://steamcommunity.com/sharedfiles/filedetails*"
          "https://steamcommunity.com/workshop/filedetails*"
          "https://steamcommunity.com/workshop/browse*"
          "https://steamcommunity.com/workshop/discussions*"
          "https://steamcommunity.com/id/*"
          "https://steamcommunity.com/profiles/*"
          "https://steamcommunity.com/id/*/inventory*"
          "https://steamcommunity.com/profiles/*/inventory*"
          "https://steamcommunity.com/id/*/stats*"
          "https://steamcommunity.com/profiles/*/stats*"
          "https://steamcommunity.com/id/*/achievements/*"
          "https://steamcommunity.com/profiles/*/achievements/*"
          "https://steamcommunity.com/id/*/achievements/730*"
          "https://steamcommunity.com/profiles/*/achievements/730*"
          "https://steamcommunity.com/stats/*/achievements*"
          "https://steamcommunity.com/achievements/*"
          "https://steamcommunity.com/tradeoffer/*"
          "https://steamcommunity.com/id/*/recommended/*"
          "https://steamcommunity.com/profiles/*/recommended/*"
          "https://steamcommunity.com/id/*/badges*"
          "https://steamcommunity.com/profiles/*/badges*"
          "https://steamcommunity.com/id/*/gamecards/*"
          "https://steamcommunity.com/profiles/*/gamecards/*"
          "https://steamcommunity.com/market/multibuy*"
          "https://steamcommunity.com/games/*"
          "https://steamcommunity.com/sharedfiles/*"
          "https://steamcommunity.com/workshop/*"
          "https://steamcommunity.com/linkfilter/*"
          "https://steamcommunity.com/market/*"
          "https://steamcommunity.com/tradingcards/boostercreator*"
        ];
        platforms = platforms.all;
      };
    };
    "sticky-window-containers" = buildMozillaXpiAddon {
      pname = "sticky-window-containers";
      version = "1.0.4";
      addonId = "{a263f1ee-2fa8-4caf-be73-7421b54efa39}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3768188/sticky_window_containers-1.0.4.xpi";
      sha256 = "8809492e18d7b5fe1e3ea8c12bd660311bf93de2390b7dba959fe4fffa35d72d";
      meta = with lib;
      {
        homepage = "https://github.com/chronakis/firefox-sticky-window-containers";
        description = "Tabs open in the same container as the first tab in the window.";
        license = licenses.mpl20;
        mozPermissions = [
          "<all_urls>"
          "contextualIdentities"
          "cookies"
          "tabs"
          "webNavigation"
        ];
        platforms = platforms.all;
      };
    };
    "streetpass-for-mastodon" = buildMozillaXpiAddon {
      pname = "streetpass-for-mastodon";
      version = "2024.1";
      addonId = "streetpass@streetpass.social";
      url = "https://addons.mozilla.org/firefox/downloads/file/4239700/streetpass_for_mastodon-2024.1.xpi";
      sha256 = "9e711dbed82ef3e2444327007738c6474320347679683936539c4f2454116028";
      meta = with lib;
      {
        homepage = "https://streetpass.social/";
        description = "Find your people on Mastodon";
        license = licenses.mit;
        mozPermissions = [ "storage" "https://*/*" "http://*/*" ];
        platforms = platforms.all;
      };
    };
    "stylebot-web" = buildMozillaXpiAddon {
      pname = "stylebot-web";
      version = "4.5.0";
      addonId = "{52bda3fd-dc48-4b3d-a7b9-58af57879f1e}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5284106/stylebot_web-4.5.0.xpi";
      sha256 = "ae3c4fda099b96c60b746f41ab9838d6376b0f256b8ad81989d6d3e1a58a0051";
      meta = with lib;
      {
        homepage = "https://stylebot.dev/";
        description = "Don't like how a website looks? Change it.";
        license = licenses.mit;
        mozPermissions = [
          "tabs"
          "storage"
          "contextMenus"
          "unlimitedStorage"
          "alarms"
          "idle"
          "identity"
          "<all_urls>"
          "https://stylebot.dev/*"
          "https://gallery.stylebot.dev/*"
        ];
        platforms = platforms.all;
      };
    };
    "stylus" = buildMozillaXpiAddon {
      pname = "stylus";
      version = "2.4.21";
      addonId = "{7a7a4a92-a2a0-41d1-9fd7-1e92480d612d}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5485084/styl_us-2.4.21.xpi";
      sha256 = "3458096a17a446ef9772efc165ee1a3ea6b25f7fedee0105ba9bbfa9d4aaddd4";
      meta = with lib;
      {
        homepage = "https://add0n.com/stylus.html";
        description = "Redesign your favorite websites with Stylus, an actively developed and community driven userstyles manager. Easily install custom themes from popular online repositories, or create, edit, and manage your own personalized CSS stylesheets.";
        license = licenses.gpl3;
        mozPermissions = [
          "alarms"
          "contextMenus"
          "storage"
          "tabs"
          "unlimitedStorage"
          "webNavigation"
          "webRequest"
          "webRequestBlocking"
          "<all_urls>"
          "https://userstyles.org/*"
        ];
        platforms = platforms.all;
      };
    };
    "substitoot" = buildMozillaXpiAddon {
      pname = "substitoot";
      version = "0.7.2.0";
      addonId = "substitoot@kludge.guru";
      url = "https://addons.mozilla.org/firefox/downloads/file/4236602/substitoot-0.7.2.0.xpi";
      sha256 = "d5ab92a848e479bc1149b980554b18c32efb765ed34023a7aa0a33a68567aa02";
      meta = with lib;
      {
        homepage = "https://github.com/virtulis/substitoot";
        description = "A transparent toot fetcher for Mastodon. Loads missing replies to boosted toots in your feed directly from the source server.\n\nMake sure you set your home instance(s) in preferences to start using this!";
        license = licenses.mit;
        mozPermissions = [ "storage" "scripting" ];
        platforms = platforms.all;
      };
    };
    "super-agent" = buildMozillaXpiAddon {
      pname = "super-agent";
      version = "4.7.11";
      addonId = "{a9cc4ef5-1149-47a9-8b94-490f324fe157}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5443997/super_agent-4.7.11.xpi";
      sha256 = "dc0e1344779b8e11b5b463fa37f8b90cd195fe8f38ea9bacb4d85e53bf2332d6";
      meta = with lib;
      {
        description = "Super Agent automatically fills out website's cookie consent forms for you based on your preferences. Super Agent will save you a lot of clicks and let you take control of your privacy in a very easy way.";
        license = {
          shortName = "super-agent";
          fullName = "End-User License Agreement for Super Agent - Automatic cookie consent";
          url = "https://addons.mozilla.org/en-US/firefox/addon/super-agent/eula/";
          free = false;
        };
        mozPermissions = [
          "storage"
          "theme"
          "tabs"
          "cookies"
          "activeTab"
          "http://*/*"
          "https://*/*"
        ];
        platforms = platforms.all;
      };
    };
    "surfingkeys" = buildMozillaXpiAddon {
      pname = "surfingkeys";
      version = "1.19.5";
      addonId = "{a8332c60-5b6d-41ee-bfc8-e9bb331d34ad}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5379774/surfingkeys_ff-1.19.5.xpi";
      sha256 = "ef3ed9b2d5566fa468023e0fc354df8d32a71d0d3c329a3b25a79dc76fd76672";
      meta = with lib;
      {
        homepage = "https://github.com/brookhong/Surfingkeys";
        description = "Rich shortcuts for you to click links / switch tabs / scroll pages or DIVs / capture full page or DIV etc, let you use the browser like vim, plus an embed vim editor.\n\nhttps://github.com/brookhong/Surfingkeys";
        license = licenses.mit;
        mozPermissions = [
          "nativeMessaging"
          "tabs"
          "history"
          "bookmarks"
          "scripting"
          "storage"
          "sessions"
          "downloads"
          "topSites"
          "clipboardRead"
          "clipboardWrite"
          "cookies"
          "contextualIdentities"
          "<all_urls>"
          "tabGroups"
        ];
        platforms = platforms.all;
      };
    };
    "swedish-dictionary" = buildMozillaXpiAddon {
      pname = "swedish-dictionary";
      version = "1.21";
      addonId = "swedish@dictionaries.addons.mozilla.org";
      url = "https://addons.mozilla.org/firefox/downloads/file/3539390/gorans_hemmasnickrade_ordli-1.21.xpi";
      sha256 = "7d2ce7f7bfb65cfb5dd4138686acd977cf589c6ce91fc342ae5e2e26a09d1dbe";
      meta = with lib;
      {
        description = "Swedish spell-check dictionary.";
        license = licenses.lgpl3;
        mozPermissions = [];
        platforms = platforms.all;
      };
    };
    "swift-selection-search" = buildMozillaXpiAddon {
      pname = "swift-selection-search";
      version = "3.49.0";
      addonId = "jid1-KdTtiCj6wxVAFA@jetpack";
      url = "https://addons.mozilla.org/firefox/downloads/file/4473415/swift_selection_search-3.49.0.xpi";
      sha256 = "39c2073636f7d8c3e49002a930e0b569efc751e7beb46f7ed7f17c44b3c1680f";
      meta = with lib;
      {
        homepage = "https://github.com/CanisLupus/swift-selection-search";
        description = "Swiftly access your search engines in a popup panel when you select text in a webpage. Context menu also included!";
        license = licenses.mit;
        mozPermissions = [
          "<all_urls>"
          "clipboardWrite"
          "contextMenus"
          "search"
          "storage"
          "webNavigation"
          "webRequest"
          "webRequestBlocking"
        ];
        platforms = platforms.all;
      };
    };
    "switchyomega" = buildMozillaXpiAddon {
      pname = "switchyomega";
      version = "2.5.10";
      addonId = "switchyomega@feliscatus.addons.mozilla.org";
      url = "https://addons.mozilla.org/firefox/downloads/file/848109/switchyomega-2.5.10.xpi";
      sha256 = "dfefc2da59eeb2e92a32fc75fb05426feeea4c39ee01b7a797395ed29ed7cf77";
      meta = with lib;
      {
        homepage = "https://github.com/FelisCatus/SwitchyOmega";
        description = "Manage and switch between multiple proxies quickly &amp; easily.";
        license = licenses.gpl3;
        mozPermissions = [
          "proxy"
          "tabs"
          "alarms"
          "storage"
          "webRequest"
          "downloads"
          "webRequestBlocking"
          "contextMenus"
          "http://*/*"
          "https://*/*"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "tab-counter-plus" = buildMozillaXpiAddon {
      pname = "tab-counter-plus";
      version = "3.4";
      addonId = "tab-counter-plus@Loirooriol";
      url = "https://addons.mozilla.org/firefox/downloads/file/3722375/tab_counter_plus-3.4.xpi";
      sha256 = "98e0d3b5c7f27c4811106a9564fd0fbd13c70856bb6f91bff25c6e9905fbdeb5";
      meta = with lib;
      {
        homepage = "https://github.com/Loirooriol/tab-counter-plus";
        description = "Shows the number of tabs in each window. Efficient and customizable.";
        license = licenses.asl20;
        mozPermissions = [ "storage" ];
        platforms = platforms.all;
      };
    };
    "tab-reloader" = buildMozillaXpiAddon {
      pname = "tab-reloader";
      version = "0.7.0";
      addonId = "jid0-bnmfwWw2w2w4e4edvcdDbnMhdVg@jetpack";
      url = "https://addons.mozilla.org/firefox/downloads/file/5168257/tab_reloader-0.7.0.xpi";
      sha256 = "2a8bf8d8ba788185e79288668266e91eaf60b0d24633becc9b7a495a210850f7";
      meta = with lib;
      {
        homepage = "https://webextension.org/listing/tab-reloader.html";
        description = "An easy-to-use tab reloader with custom reloading time settings for individual tabs";
        license = licenses.mpl20;
        mozPermissions = [
          "storage"
          "tabs"
          "alarms"
          "webNavigation"
          "contextMenus"
          "idle"
          "scripting"
          "offscreen"
          "declarativeNetRequestWithHostAccess"
        ];
        platforms = platforms.all;
      };
    };
    "tab-retitle" = buildMozillaXpiAddon {
      pname = "tab-retitle";
      version = "1.5.2";
      addonId = "{e855175b-f84a-429d-85d6-a61831c8291c}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3468684/tab_retitle-1.5.2.xpi";
      sha256 = "3f4171f19bd37b5f6198f5db8beb49ca2c5c5cc426fae5435ca04c3533f4e22a";
      meta = with lib;
      {
        description = "Change tab titles easily!\n+ Persists through sessions\n+ Domain level re-titling\n+ Regex replacements\nand much more!";
        license = licenses.mit;
        mozPermissions = [
          "activeTab"
          "tabs"
          "storage"
          "<all_urls>"
          "contextMenus"
          "bookmarks"
        ];
        platforms = platforms.all;
      };
    };
    "tab-session-manager" = buildMozillaXpiAddon {
      pname = "tab-session-manager";
      version = "7.4.0";
      addonId = "Tab-Session-Manager@sienori";
      url = "https://addons.mozilla.org/firefox/downloads/file/4905104/tab_session_manager-7.4.0.xpi";
      sha256 = "10ddc3bc27179cb32962fa8629e87d9d2c3897a604ba347666ebe16a1488751b";
      meta = with lib;
      {
        homepage = "https://tab-session-manager.sienori.com/";
        description = "Save and restore the state of windows and tabs. It also supports automatic saving and cloud sync.";
        license = licenses.mpl20;
        mozPermissions = [
          "storage"
          "unlimitedStorage"
          "tabs"
          "tabGroups"
          "cookies"
          "downloads"
          "identity"
          "alarms"
        ];
        platforms = platforms.all;
      };
    };
    "tab-stash" = buildMozillaXpiAddon {
      pname = "tab-stash";
      version = "3.5.1";
      addonId = "tab-stash@condordes.net";
      url = "https://addons.mozilla.org/firefox/downloads/file/5258416/tab_stash-3.5.1.xpi";
      sha256 = "6b89c985b4792e5453db856e7ab8289e2bb0530f7109183fbed042377ed37e0e";
      meta = with lib;
      {
        homepage = "https://josh-berry.github.io/tab-stash/";
        description = "Easily save and organize batches of tabs as bookmarks. Clear your tabs, clear your mind. Only for Firefox.";
        license = licenses.mpl20;
        mozPermissions = [
          "sessions"
          "tabs"
          "tabHide"
          "tabGroups"
          "bookmarks"
          "contextMenus"
          "browserSettings"
          "storage"
          "unlimitedStorage"
          "contextualIdentities"
          "cookies"
        ];
        platforms = platforms.all;
      };
    };
    "tab-unload-for-tree-style-tab" = buildMozillaXpiAddon {
      pname = "tab-unload-for-tree-style-tab";
      version = "6.20";
      addonId = "{7aa0a466-58f8-427b-8cd2-e94645c4edc2}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5048454/tab_unload_for_tree_style_tab-6.20.xpi";
      sha256 = "d9307f96b71b25ddd4251acf3c2822f1fd7b01156d94f8e146f90ebeba64640f";
      meta = with lib;
      {
        homepage = "https://github.com/Lej77/tab-unloader-for-tree-style-tab";
        description = "Tab unload options for Tree Style Tab.";
        license = licenses.gpl3;
        mozPermissions = [ "storage" "menus" ];
        platforms = platforms.all;
      };
    };
    "tab-unloader-we" = buildMozillaXpiAddon {
      pname = "tab-unloader-we";
      version = "2020.1.2";
      addonId = "tab-unloader-we@afnankhan";
      url = "https://addons.mozilla.org/firefox/downloads/file/3497629/tab_unloader_we-2020.1.2.xpi";
      sha256 = "0424c8b3709955566b21c918e61fbb668e60904415b63b5f13485c88f2de3a59";
      meta = with lib;
      {
        description = "Unload tabs to free up system resources";
        license = licenses.mit;
        mozPermissions = [ "storage" "menus" "tabs" "bookmarks" "*://*/*" ];
        platforms = platforms.all;
      };
    };
    "tabcenter-reborn" = buildMozillaXpiAddon {
      pname = "tabcenter-reborn";
      version = "3.0.2";
      addonId = "tabcenter-reborn@ariasuni";
      url = "https://addons.mozilla.org/firefox/downloads/file/4631653/tabcenter_reborn-3.0.2.xpi";
      sha256 = "47dc2967afd4bc1774807e52ebc1ccdef909864f873fbbc03e382d47054c24c5";
      meta = with lib;
      {
        homepage = "https://codeberg.org/ariasuni/tabcenter-reborn";
        description = "Simple and powerful vertical tab bar";
        license = licenses.mpl20;
        mozPermissions = [
          "<all_urls>"
          "bookmarks"
          "browserSettings"
          "contextualIdentities"
          "cookies"
          "menus"
          "menus.overrideContext"
          "search"
          "sessions"
          "storage"
          "tabs"
          "theme"
          "webNavigation"
        ];
        platforms = platforms.all;
      };
    };
    "tablissng" = buildMozillaXpiAddon {
      pname = "tablissng";
      version = "1.9.0";
      addonId = "extension@tabliss-maintained";
      url = "https://addons.mozilla.org/firefox/downloads/file/5508656/tablissng-1.9.0.xpi";
      sha256 = "495b7b6bdf6d790f4216eea2a938ca808a637f4088456ec3d3e214ec52549451";
      meta = with lib;
      {
        homepage = "https://github.com/BookCatKid/TablissNG";
        description = "A beautiful, customizable New Tab page with various backgrounds and widgets. This is an actively maintained fork of the original Tabliss, with merged community contributions and ongoing updates.";
        license = licenses.gpl3;
        mozPermissions = [ "storage" "search" "identity" ];
        platforms = platforms.all;
      };
    };
    "tabwrangler" = buildMozillaXpiAddon {
      pname = "tabwrangler";
      version = "9.3.0";
      addonId = "{81b74d53-9416-4fb3-afa2-ab46684b253b}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5447409/tabwrangler-9.3.0.xpi";
      sha256 = "22b166f8e8e745b63d66761a47650a76577d3bcd0dab4a008f8b4293940b7ee6";
      meta = with lib;
      {
        homepage = "https://tabwrangler.com/";
        description = "Automatically closes inactive tabs and makes it easy to get them back";
        license = licenses.mit;
        mozPermissions = [
          "alarms"
          "contextMenus"
          "sessions"
          "storage"
          "tabGroups"
          "tabs"
        ];
        platforms = platforms.all;
      };
    };
    "tampermonkey" = buildMozillaXpiAddon {
      pname = "tampermonkey";
      version = "5.5.1";
      addonId = "firefox@tampermonkey.net";
      url = "https://addons.mozilla.org/firefox/downloads/file/5362658/tampermonkey-5.5.1.xpi";
      sha256 = "c0be9dbd0c5f46efdd39581bd0773a6c2f875a65ae806167fc2ed0107c89583f";
      meta = with lib;
      {
        homepage = "https://tampermonkey.net";
        description = "Tampermonkey is the world's most popular userscript manager.";
        license = {
          shortName = "tampermonkey";
          fullName = "End-User License Agreement for Tampermonkey";
          url = "https://addons.mozilla.org/en-US/firefox/addon/tampermonkey/eula/";
          free = false;
        };
        mozPermissions = [
          "alarms"
          "notifications"
          "tabs"
          "idle"
          "webNavigation"
          "webRequest"
          "webRequestBlocking"
          "unlimitedStorage"
          "storage"
          "contextMenus"
          "clipboardWrite"
          "cookies"
          "downloads"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "tasks-for-canvas" = buildMozillaXpiAddon {
      pname = "tasks-for-canvas";
      version = "1.3.2";
      addonId = "tasksforcanvas@jtchengdev.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/4180681/tasks_for_canvas-1.3.2.xpi";
      sha256 = "37b29242329754a9c937c02a979e79ec995b9ecd44c41bdeb176e69bb023686e";
      meta = with lib;
      {
        homepage = "https://github.com/jtcheng26/canvas-task-extension";
        description = "A better to-do list sidebar for Canvas. The Tasks browser extension for Canvas™ updates the Canvas dashboard sidebar to show all of your weekly assignments and track your progress throughout the week.";
        license = licenses.mit;
        mozPermissions = [
          "storage"
          "https://tasksforcanvas.onrender.com/*"
          "https://canvas-task-static.onrender.com/*"
          "https://*/*"
        ];
        platforms = platforms.all;
      };
    };
    "temporary-containers" = buildMozillaXpiAddon {
      pname = "temporary-containers";
      version = "1.9.2";
      addonId = "{c607c8df-14a7-4f28-894f-29e8722976af}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3723251/temporary_containers-1.9.2.xpi";
      sha256 = "3340a08c29be7c83bd0fea3fc27fde71e4608a4532d932114b439aa690e7edc0";
      meta = with lib;
      {
        homepage = "https://github.com/stoically/temporary-containers";
        description = "Open tabs, websites, and links in automatically managed disposable containers which isolate the data websites store (cookies, storage, and more) from each other, enhancing your privacy and security while you browse.";
        license = licenses.mit;
        mozPermissions = [
          "<all_urls>"
          "contextMenus"
          "contextualIdentities"
          "cookies"
          "management"
          "storage"
          "tabs"
          "webRequest"
          "webRequestBlocking"
        ];
        platforms = platforms.all;
      };
    };
    "temporary-containers-plus" = buildMozillaXpiAddon {
      pname = "temporary-containers-plus";
      version = "2.1.7";
      addonId = "{1ea2fa75-677e-4702-b06a-50fc7d06fe7e}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5254871/temporary_containers_plus-2.1.7.xpi";
      sha256 = "cc64bd80def64be4afc1b9a38488377b7602830aa066b92efb4674464a53f341";
      meta = with lib;
      {
        homepage = "https://github.com/GodKratos/temporary-containers";
        description = "Open tabs, websites, and links in automatically managed disposable containers. Containers isolate the data websites store (cookies, cache, and more) from each other, further enhancing your privacy while you browse.";
        license = licenses.mit;
        mozPermissions = [
          "<all_urls>"
          "contextMenus"
          "contextualIdentities"
          "cookies"
          "management"
          "storage"
          "tabs"
          "webRequest"
          "webRequestBlocking"
        ];
        platforms = platforms.all;
      };
    };
    "terms-of-service-didnt-read" = buildMozillaXpiAddon {
      pname = "terms-of-service-didnt-read";
      version = "6.0.1";
      addonId = "jid0-3GUEt1r69sQNSrca5p8kx9Ezc3U@jetpack";
      url = "https://addons.mozilla.org/firefox/downloads/file/5224410/terms_of_service_didnt_read-6.0.1.xpi";
      sha256 = "dd845209a102ef0c80ebe1d86177f331434a48855db7c57790c77f2ca167d5bc";
      meta = with lib;
      {
        homepage = "http://tosdr.org";
        description = "“I have read and agree to the Terms” is the biggest lie on the web. We aim to fix that. Get informed instantly about websites' terms &amp; privacy policies, with ratings and summaries from the www.tosdr.org initiative.";
        license = licenses.agpl3Plus;
        mozPermissions = [ "tabs" "storage" "alarms" ];
        platforms = platforms.all;
      };
    };
    "tetrio-plus" = buildMozillaXpiAddon {
      pname = "tetrio-plus";
      version = "0.28.2";
      addonId = "tetrio-plus@example.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5045314/tetrio_plus-0.28.2.xpi";
      sha256 = "de0c345210f8c8588877f2d6550121bf84189e52e0a54f6e393f46bc4e8cf14f";
      meta = with lib;
      {
        description = "Custom skins, background music, sound effects, (animated) backgrounds, input display, and touch control support for TETR.IO.";
        license = licenses.mit;
        mozPermissions = [
          "webRequest"
          "webRequestBlocking"
          "unlimitedStorage"
          "storage"
          "*://*.tetr.io/*"
          "https://tetr.io/*"
        ];
        platforms = platforms.all;
      };
    };
    "text-contrast-for-dark-themes" = buildMozillaXpiAddon {
      pname = "text-contrast-for-dark-themes";
      version = "2.1.6";
      addonId = "jid1-nMVE2oP40qeQDQ@jetpack";
      url = "https://addons.mozilla.org/firefox/downloads/file/3462082/text_contrast_for_dark_themes-2.1.6.xpi";
      sha256 = "e768c13a4fa10e4dc2ce54f0539dd5a115c76babe6c044ae1115966f6062244d";
      meta = with lib;
      {
        description = "Fixes low-contrast text when using a dark desktop theme.";
        license = licenses.mit;
        mozPermissions = [ "<all_urls>" "storage" "tabs" "webNavigation" ];
        platforms = platforms.all;
      };
    };
    "textern" = buildMozillaXpiAddon {
      pname = "textern";
      version = "0.8";
      addonId = "textern@jlebon.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/4123022/textern-0.8.xpi";
      sha256 = "e7c6dab734b44148ab10b1d3db016059d571bf7b0537c4f33c153e00327225ee";
      meta = with lib;
      {
        homepage = "https://github.com/jlebon/textern";
        description = "Edit text in your favourite external editor!";
        license = licenses.gpl3;
        mozPermissions = [
          "notifications"
          "nativeMessaging"
          "storage"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "tft-trade-extension" = buildMozillaXpiAddon {
      pname = "tft-trade-extension";
      version = "3.0.69";
      addonId = "{3df9c1b1-fddd-4c8f-9b79-13d23f33aa48}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5446409/tft_trade_extension-3.0.69.xpi";
      sha256 = "ddbf314c29ca3f5c5bf046ec2adbcc345c334b54b081e27d634e9745c9330fe5";
      meta = with lib;
      {
        description = "An extension which integrates Discord branded tools into your browser. It provides safer and easier trading in Path of Exile.";
        license = {
          shortName = "allrightsreserved";
          fullName = "All Rights Reserved";
          url = "https://en.wikipedia.org/w/index.php?title=All_rights_reserved&oldid=1101263186";
          free = false;
        };
        mozPermissions = [
          "sidePanel"
          "storage"
          "tabs"
          "notifications"
          "https://poe.ninja/*"
          "https://raw.githubusercontent.com/The-Forbidden-Trove/*"
          "https://forbiddentrove.com/*"
          "https://*.pathofexile.com/account/view-profile/*"
          "https://poe.game.daum.net/account/view-profile/*"
          "https://poe.game.qq.com/account/view-profile/*"
          "https://www.pathofexile.com/account/view-profile/*"
          "https://*.pathofexile.com/guild/*"
          "https://*.pathofexile.com/my-guild/*"
          "https://poe.game.daum.net/guild/*"
          "https://poe.game.daum.net/my-guild/*"
          "https://poe.game.qq.com/guild/*"
          "https://poe.game.qq.com/my-guild/*"
          "https://www.pathofexile.com/guild/*"
          "https://www.pathofexile.com/my-guild/*"
          "https://*.pathofexile.com/trade*"
          "https://*.pathofexile2.com/*/trade*"
          "https://*.pathofexile2.com/trade*"
          "https://pathofexile2.com/*/trade*"
          "https://pathofexile2.com/trade*"
          "https://pathofexile2.kakaogames.com/trade*"
          "https://poe.game.daum.net/trade*"
          "https://poe.game.qq.com/trade*"
          "https://poe.kakaogames.com/trade*"
          "https://www.pathofexile.com/trade*"
          "https://www.pathofexile2.com/*/trade*"
          "https://www.pathofexile2.com/trade*"
        ];
        platforms = platforms.all;
      };
    };
    "the-camelizer-price-history-ch" = buildMozillaXpiAddon {
      pname = "the-camelizer-price-history-ch";
      version = "3.0.15";
      addonId = "izer@camelcamelcamel.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/4075638/the_camelizer_price_history_ch-3.0.15.xpi";
      sha256 = "6c799742bb52cba018b109022b23ff3d95bf32481037e42ed50dd31dc9dcf07a";
      meta = with lib;
      {
        homepage = "https://camelcamelcamel.com/camelizer";
        description = "Add price history charts and price watch features to Firefox when viewing product pages on Amazon.  Use it to make informed purchasing decisions and to receive price drop alerts via email, Twitter, or RSS feed.";
        license = {
          shortName = "allrightsreserved";
          fullName = "All Rights Reserved";
          url = "https://en.wikipedia.org/w/index.php?title=All_rights_reserved&oldid=1101263186";
          free = false;
        };
        mozPermissions = [
          "tabs"
          "activeTab"
          "storage"
          "https://*.camelcamelcamel.com/*"
          "https://camelcamelcamel.com/*"
          "https://*.amazon.com/*"
          "https://*.amazon.co.uk/*"
          "https://*.amazon.fr/*"
          "https://*.amazon.de/*"
          "https://*.amazon.es/*"
          "https://*.amazon.ca/*"
          "https://*.amazon.it/*"
          "https://*.amazon.com.au/*"
        ];
        platforms = platforms.all;
      };
    };
    "the-media-player" = buildMozillaXpiAddon {
      pname = "the-media-player";
      version = "0.2.0";
      addonId = "{9051e1b5-f28b-48d2-af1c-b1cbd8a3d0e0}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3780387/the_media_player-0.2.0.xpi";
      sha256 = "a08a7bead8346e67a966bae3c513668772b65ce8c362dd40d8ed49a4ec8931d8";
      meta = with lib;
      {
        description = "A powerful media player built on top of the video.js project with HTTP Live Streaming (HSL), speed control, and playlist support";
        license = licenses.mpl20;
        mozPermissions = [ "storage" "contextMenus" "notifications" ];
        platforms = platforms.all;
      };
    };
    "theater-mode-for-youtube" = buildMozillaXpiAddon {
      pname = "theater-mode-for-youtube";
      version = "0.2.7";
      addonId = "{b8326f03-322f-4112-96bd-e7996548d99f}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4856559/theater_mode_for_youtube-0.2.7.xpi";
      sha256 = "109de0e85c52eac391067606839b61d6b18fecc1786c2851be8ec24d8523128a";
      meta = with lib;
      {
        homepage = "https://webextension.org/listing/youtube-tools.html?theater";
        description = "Force YouTube to open in its player in the theater mode";
        license = licenses.mpl20;
        mozPermissions = [ "storage" "*://www.youtube.com/*" ];
        platforms = platforms.all;
      };
    };
    "theme-nord-polar-night" = buildMozillaXpiAddon {
      pname = "theme-nord-polar-night";
      version = "1.18";
      addonId = "{758478b6-29f3-4d69-ab17-c49fe568ed80}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3786274/nord_polar_night_theme-1.18.xpi";
      sha256 = "3a871b7ad5f78fe929b14d12afca722155bf47382d94da53bc9db899b78ec34c";
      meta = with lib;
      {
        homepage = "https://github.com/ChristosBouronikos/Nord-Polar-Night-Theme";
        description = "https://paypal.me/christosbouronikos";
        mozPermissions = [];
        platforms = platforms.all;
      };
    };
    "themesong-for-youtube-music" = buildMozillaXpiAddon {
      pname = "themesong-for-youtube-music";
      version = "26.10.2";
      addonId = "{6458ac08-a9d7-4e42-a1b0-f0c43bf90f7d}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5157657/themesong_for_youtube_music-26.10.2.xpi";
      sha256 = "2f9d6729141dc04caee770c768f5de161030b285622becffcbf584d0fc780169";
      meta = with lib;
      {
        homepage = "https://www.themesong.app";
        description = "Enhancer for YouTube Music™. Dynamic Themes, Visualizers, Lyrics, Sleep Timer, and more!";
        license = {
          shortName = "allrightsreserved";
          fullName = "All Rights Reserved";
          url = "https://en.wikipedia.org/w/index.php?title=All_rights_reserved&oldid=1101263186";
          free = false;
        };
        mozPermissions = [
          "https://music.youtube.com/*"
          "https://*.googleusercontent.com/*"
          "https://*.ytimg.com/*"
          "storage"
          "notifications"
          "scripting"
          "search"
        ];
        platforms = platforms.all;
      };
    };
    "time-zone-converter-savvy-time" = buildMozillaXpiAddon {
      pname = "time-zone-converter-savvy-time";
      version = "2026.12.1";
      addonId = "yuriy@savvytime.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5410264/time_zone_converter_savvy_time-2026.12.1.xpi";
      sha256 = "b6ae4509adfb390971401a8b0d24c03b635786792be935c0f286cd8d16daceb5";
      meta = with lib;
      {
        homepage = "https://savvytime.com/converter";
        description = "World clock, time zone converter and meeting planner. Compare cities, find the best time to meet and convert EST, IST and UTC.";
        license = licenses.mpl20;
        mozPermissions = [ "storage" "alarms" "contextMenus" ];
        platforms = platforms.all;
      };
    };
    "to-deepl" = buildMozillaXpiAddon {
      pname = "to-deepl";
      version = "0.9.3";
      addonId = "{db420ff1-427a-4cda-b5e7-7d395b9f16e1}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4441395/to_deepl-0.9.3.xpi";
      sha256 = "1596674c306b15daec916e25c19682d367d6729715347b8e1791e8ecbce8d4aa";
      meta = with lib;
      {
        homepage = "https://github.com/xpmn/firefox-to-deepl/";
        description = "Right-click on a section of text and click on \"To DeepL\" to translate it to your language. Default language is selected in extension preferences.";
        license = licenses.mit;
        mozPermissions = [ "activeTab" "contextMenus" "storage" ];
        platforms = platforms.all;
      };
    };
    "to-google-translate" = buildMozillaXpiAddon {
      pname = "to-google-translate";
      version = "4.3.1";
      addonId = "jid1-93WyvpgvxzGATw@jetpack";
      url = "https://addons.mozilla.org/firefox/downloads/file/4575673/to_google_translate-4.3.1.xpi";
      sha256 = "fa52fbf9cc36bd5c458ee5bdf0a3121c6291d2e0b06008944233e9e9a78348b8";
      meta = with lib;
      {
        homepage = "https://github.com/itsecurityco/to-google-translate";
        description = "Right-click a section of text and click the Translate icon next to it to text translate or listen to it in your language.";
        license = licenses.mpl20;
        mozPermissions = [
          "http://*/*"
          "https://*/*"
          "contextMenus"
          "storage"
          "webRequest"
          "webRequestBlocking"
          "tabs"
          "*://translate.google.com/*"
          "*://translate.google.cn/*"
          "*://translate.googleusercontent.com/*"
          "*://translate.googleusercontent.cn/*"
        ];
        platforms = platforms.all;
      };
    };
    "toggl-button-time-tracker" = buildMozillaXpiAddon {
      pname = "toggl-button-time-tracker";
      version = "4.12.0";
      addonId = "toggl-button@toggl.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5449334/toggl_button_time_tracker-4.12.0.xpi";
      sha256 = "e2984816432b5e8d7ab9d8c4b709eeadf763e4b487530754f1de3701b1491d88";
      meta = with lib;
      {
        homepage = "https://toggl.com/track/";
        description = "Puts a timer into any web tool and allows quick real time productivity tracking with all the data stored on your Toggl Track account. Time tracking has never been easier!";
        license = licenses.mit;
        mozPermissions = [
          "activeTab"
          "alarms"
          "contextMenus"
          "notifications"
          "scripting"
          "idle"
          "storage"
          "unlimitedStorage"
        ];
        platforms = platforms.all;
      };
    };
    "tokyo-night-v2" = buildMozillaXpiAddon {
      pname = "tokyo-night-v2";
      version = "1.0";
      addonId = "{afda92c3-008d-4d08-8766-3f1571995071}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3872556/tokyo_night_v2-1.0.xpi";
      sha256 = "35e99f6584d450412916c95af3dc3cedf4c794657c54bbc1dde900a24880cdf9";
      meta = with lib;
      {
        description = "A Tokyo Night theme, based on enkia's VS Code theme. There are other Tokyo Night themes in the addons store, but none of them actually had the right colors, so I decided to make my own.";
        license = licenses.cc-by-nc-sa-30;
        mozPermissions = [];
        platforms = platforms.all;
      };
    };
    "tomato-clock" = buildMozillaXpiAddon {
      pname = "tomato-clock";
      version = "7.8.0";
      addonId = "jid1-Kt2kYYgi32zPuw@jetpack";
      url = "https://addons.mozilla.org/firefox/downloads/file/4810430/tomato_clock-7.8.0.xpi";
      sha256 = "021d297d913c0bf3a0a1034ee0919f6ce6729097bca9342026fc9925f7f88cd1";
      meta = with lib;
      {
        homepage = "https://github.com/samueljun/tomato-clock";
        description = "A simple browser extension for managing your productivity";
        license = licenses.gpl3;
        mozPermissions = [ "notifications" "storage" "alarms" ];
        platforms = platforms.all;
      };
    };
    "toolkit-for-ynab" = buildMozillaXpiAddon {
      pname = "toolkit-for-ynab";
      version = "3.24.0";
      addonId = "{4F1FB113-D7D8-40AE-A5BA-9300EAEA0F51}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5344453/toolkit_for_ynab-3.24.0.xpi";
      sha256 = "588df7e23a4404b5fc797856166676feec49babfdd7be185081373554e7eef0f";
      meta = with lib;
      {
        homepage = "https://github.com/toolkit-for-ynab/toolkit-for-ynab";
        description = "UI customizations and tweaks for the web version of YNAB.";
        license = licenses.mit;
        mozPermissions = [
          "http://*.youneedabudget.com/*"
          "https://*.youneedabudget.com/*"
          "https://*.ynab.com/*"
          "http://*.ynab.com/*"
          "storage"
        ];
        platforms = platforms.all;
      };
    };
    "topcashback-cashback-coupons" = buildMozillaXpiAddon {
      pname = "topcashback-cashback-coupons";
      version = "7.16.0.0";
      addonId = "{f89939f9-1978-4203-9802-835ce5844ce7}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5203357/topcashback_cashback_coupons-7.16.0.0.xpi";
      sha256 = "4ff767a31c50d9ab2fd395d4873b7c1d209be17eaac892ad25983c3e2d8ccc5b";
      meta = with lib;
      {
        homepage = "https://www.topcashback.com";
        description = "Join over 25 million members worldwide and get money back every time you shop online.";
        license = licenses.mit;
        mozPermissions = [
          "activeTab"
          "tabs"
          "storage"
          "unlimitedStorage"
          "cookies"
          "alarms"
          "nativeMessaging"
          "scripting"
          "webNavigation"
          "webRequest"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "topicus-keyhub" = buildMozillaXpiAddon {
      pname = "topicus-keyhub";
      version = "11.0.0";
      addonId = "keyhub@topicus.nl";
      url = "https://addons.mozilla.org/firefox/downloads/file/5228796/topicus_keyhub-11.0.0.xpi";
      sha256 = "a3d6024a6789bbc65aa55b93f435f5f0aab2773f85000b9cc3d0189e8b165935";
      meta = with lib;
      {
        homepage = "https://www.topicus-keyhub.com";
        description = "Topicus KeyHub lifts Identity &amp; Access Management to the next level with a new revolutionary security structure: central authentication and decentral autorisation.\n\nWith this add-you can easily access all your passwords stored in Topicus KeyHub.";
        license = {
          shortName = "allrightsreserved";
          fullName = "All Rights Reserved";
          url = "https://en.wikipedia.org/w/index.php?title=All_rights_reserved&oldid=1101263186";
          free = false;
        };
        mozPermissions = [
          "clipboardWrite"
          "contextMenus"
          "scripting"
          "storage"
          "tabs"
          "webRequest"
          "webRequestBlocking"
          "https://*/console*"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "torrent-control" = buildMozillaXpiAddon {
      pname = "torrent-control";
      version = "0.2.56";
      addonId = "{e6e36c9a-8323-446c-b720-a176017e38ff}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5509981/torrent_control-0.2.56.xpi";
      sha256 = "03c30fcb85c4b4e1c9be7f87b797ecc1333746c6687bad6a6464aadc027398b3";
      meta = with lib;
      {
        homepage = "https://github.com/mika-si/torrent-control";
        description = "Send torrent and magnet links to your Bittorrent client's web interface. Supports BiglyBT, Cloud Torrent, Deluge, Flood, ruTorrent, Synology Download Station, Tixati, Transmission, tTorrent, µTorrent, Vuze and qBittorrent.";
        license = licenses.mit;
        mozPermissions = [
          "contextMenus"
          "cookies"
          "notifications"
          "storage"
          "webRequest"
          "webRequestBlocking"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "tournesol" = buildMozillaXpiAddon {
      pname = "tournesol";
      version = "3.14.0";
      addonId = "{e8e831e8-8a2b-4fd8-b9f0-cd11155b476d}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4892480/tournesol_extension-3.14.0.xpi";
      sha256 = "416e130495cbccf051082cc31e0248631468ae5b81539089cbf777cddbd2bdde";
      meta = with lib;
      {
        homepage = "https://tournesol.app/";
        description = "See Tournesol recommendations on YouTube, and easily contribute to the project.";
        license = licenses.lgpl3;
        mozPermissions = [
          "https://tournesol.app/"
          "https://api.tournesol.app/"
          "https://www.youtube.com/"
          "activeTab"
          "contextMenus"
          "storage"
          "webNavigation"
          "webRequest"
          "webRequestBlocking"
          "https://*.youtube.com/*"
          "https://*.youtube.com/feed/history"
          "https://tournesol.app/*"
        ];
        platforms = platforms.all;
      };
    };
    "toxcancel" = buildMozillaXpiAddon {
      pname = "toxcancel";
      version = "1.5";
      addonId = "{135c3428-66bc-4b5b-9503-282dc00802e7}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5285524/toxcancel-1.5.xpi";
      sha256 = "23b4aaca82ab22ac83fcdd55235721591b1a400ca57835471268a89225a077b9";
      meta = with lib;
      {
        description = "Redirects to a mirror of x (ie: an instance of Nitter) when the browser is about to load an x.com page";
        license = licenses.gpl3;
        mozPermissions = [ "webRequest" "webRequestBlocking" "storage" ];
        platforms = platforms.all;
      };
    };
    "tranquility-1" = buildMozillaXpiAddon {
      pname = "tranquility-1";
      version = "3.0.26";
      addonId = "tranquility@ushnisha.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/4300302/tranquility_1-3.0.26.xpi";
      sha256 = "0effa816ae196eca8f2403c62738b182e6e7ce26477bafda8f27d3f958996330";
      meta = with lib;
      {
        homepage = "https://github.com/ushnisha/tranquility-reader-webextensions";
        description = "Tranquility Reader improves the readability of web articles by removing unnecessary elements like ads, images, social sharing widgets, and other distracting fluff.";
        license = licenses.gpl3;
        mozPermissions = [
          "<all_urls>"
          "activeTab"
          "storage"
          "alarms"
          "contextMenus"
        ];
        platforms = platforms.all;
      };
    };
    "translate-web-pages" = buildMozillaXpiAddon {
      pname = "translate-web-pages";
      version = "10.2.1.0";
      addonId = "{036a55b4-5e72-4d05-a06c-cba2dfcc134a}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4962745/traduzir_paginas_web-10.2.1.0.xpi";
      sha256 = "67f4b90279426590ccf88f85aef14509948b4e661682d938a93c0bcce94c523b";
      meta = with lib;
      {
        description = "Translate your page in real time using Google, Bing or Yandex.\nIt is not necessary to open new tabs.";
        license = licenses.mpl20;
        mozPermissions = [
          "<all_urls>"
          "storage"
          "activeTab"
          "contextMenus"
          "webRequest"
        ];
        platforms = platforms.all;
      };
    };
    "transparent-standalone-image" = buildMozillaXpiAddon {
      pname = "transparent-standalone-image";
      version = "2.2resigned1";
      addonId = "jid0-ezUl0hF1SPM9hLO5BMBkNoblB8s@jetpack";
      url = "https://addons.mozilla.org/firefox/downloads/file/4270447/transparent_standalone_image-2.2resigned1.xpi";
      sha256 = "bc7aeb16c9888c801300f818ff86737ca7e15315ab63c77acb309b42e2c0ba07";
      meta = with lib;
      {
        description = "This add-on renders standalone images on a transparent background, so you can see the image in all its glory!";
        license = licenses.mpl20;
        mozPermissions = [ "tabs" "file:///*" "*://*/*" ];
        platforms = platforms.all;
      };
    };
    "transparent-zen" = buildMozillaXpiAddon {
      pname = "transparent-zen";
      version = "0.9.5";
      addonId = "{74186d10-f6f2-4f73-b33a-83bb72e50654}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5168562/transparent_zen-0.9.5.xpi";
      sha256 = "af25a6faeada60c399bcc2ffc8ffa114ce9f0a7c92fe18400e7791ee95dca0b4";
      meta = with lib;
      {
        description = "Applies custom styles to make your favorite websites transparent.";
        license = licenses.mit;
        mozPermissions = [ "activeTab" "storage" "tabs" "<all_urls>" ];
        platforms = platforms.all;
      };
    };
    "tree-style-tab" = buildMozillaXpiAddon {
      pname = "tree-style-tab";
      version = "4.5.3";
      addonId = "treestyletab@piro.sakura.ne.jp";
      url = "https://addons.mozilla.org/firefox/downloads/file/5469702/tree_style_tab-4.5.3.xpi";
      sha256 = "4cda37c964d1df15f2483406efb03877992166737380001f8eaf9efaa9e5dbf8";
      meta = with lib;
      {
        homepage = "https://github.com/piroor/treestyletab";
        description = "Show tabs like a tree.";
        license = {
          shortName = "tree-style-tab";
          fullName = "Tree Style Tab License, primarily MPL 2.0";
          url = "https://github.com/piroor/treestyletab/blob/trunk/COPYING.txt";
          free = true;
        };
        mozPermissions = [
          "activeTab"
          "contextualIdentities"
          "cookies"
          "menus"
          "menus.overrideContext"
          "notifications"
          "search"
          "sessions"
          "storage"
          "tabGroups"
          "tabs"
          "theme"
        ];
        platforms = platforms.all;
      };
    };
    "tridactyl" = buildMozillaXpiAddon {
      pname = "tridactyl";
      version = "1.25.2";
      addonId = "tridactyl.vim@cmcaine.co.uk";
      url = "https://addons.mozilla.org/firefox/downloads/file/5404885/tridactyl_vim-1.25.2.xpi";
      sha256 = "77a0dcdf0b6afe1708fbbd90c5558ec4b93b81c55680354ca2bcb6e3ecd96bf9";
      meta = with lib;
      {
        homepage = "https://tridactyl.xyz";
        description = "Vim, but in your browser. Replace Firefox's control mechanism with one modelled on Vim.\n\nThis addon is very usable, but is in an early stage of development. We intend to implement the majority of Vimperator's features.";
        license = licenses.asl20;
        mozPermissions = [
          "activeTab"
          "bookmarks"
          "browsingData"
          "contextMenus"
          "contextualIdentities"
          "cookies"
          "clipboardWrite"
          "clipboardRead"
          "downloads"
          "find"
          "history"
          "search"
          "sessions"
          "storage"
          "tabHide"
          "tabs"
          "topSites"
          "management"
          "nativeMessaging"
          "webNavigation"
          "webRequest"
          "webRequestBlocking"
          "proxy"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "tst-active-tab-on-scroll-bar" = buildMozillaXpiAddon {
      pname = "tst-active-tab-on-scroll-bar";
      version = "1.3.2";
      addonId = "tst-active-tab-on-scrollbar@piro.sakura.ne.jp";
      url = "https://addons.mozilla.org/firefox/downloads/file/4255623/tst_active_tab_on_scroll_bar-1.3.2.xpi";
      sha256 = "48b1e34aff6f0432167d62f34c1a59015260cdf624e3860a75a4ed502bf88b6b";
      meta = with lib;
      {
        description = "Provides a marker to indicate active tab position in Tree Style Tab sidebar.";
        license = licenses.mpl20;
        mozPermissions = [ "tabs" "storage" ];
        platforms = platforms.all;
      };
    };
    "tst-bookmarks-subpanel" = buildMozillaXpiAddon {
      pname = "tst-bookmarks-subpanel";
      version = "2.1";
      addonId = "tst-bookmarks-subpanel@piro.sakura.ne.jp";
      url = "https://addons.mozilla.org/firefox/downloads/file/4900499/tst_bookmarks_subpanel-2.1.xpi";
      sha256 = "a822ebb72aacb41d556e97ca0b51c7a89b9be3e586c0ddc472a16cea1f852bbb";
      meta = with lib;
      {
        description = "Provides a bookmarks subpanel for Tree Style Tab's sidebar.";
        license = licenses.mpl20;
        mozPermissions = [ "bookmarks" "browserSettings" "storage" ];
        platforms = platforms.all;
      };
    };
    "tst-fade-old-tabs" = buildMozillaXpiAddon {
      pname = "tst-fade-old-tabs";
      version = "1.0.2";
      addonId = "tst_fade_old_tabs@emvaized.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/4347144/tst_fade_old_tabs-1.0.2.xpi";
      sha256 = "93b8a7d572886d7e4d45728442d8c2442c558772b8402f91e30a1f17f37bf661";
      meta = with lib;
      {
        description = "This TST addon fades away tabs that hasn't been visited for a while";
        license = licenses.mpl20;
        mozPermissions = [ "tabs" "storage" ];
        platforms = platforms.all;
      };
    };
    "tst-indent-line" = buildMozillaXpiAddon {
      pname = "tst-indent-line";
      version = "1.3.5";
      addonId = "tst-indent-line@piro.sakura.ne.jp";
      url = "https://addons.mozilla.org/firefox/downloads/file/5078055/tst_indent_line-1.3.5.xpi";
      sha256 = "2f226e813136de2993d28276528ef558881ea92d3de0b4bec0f13e1a837bf942";
      meta = with lib;
      {
        description = "Provides indent line for Tree Style Tab sidebar.";
        license = licenses.mpl20;
        mozPermissions = [ "tabs" "storage" ];
        platforms = platforms.all;
      };
    };
    "tst-lock-tree-collapsed" = buildMozillaXpiAddon {
      pname = "tst-lock-tree-collapsed";
      version = "1.4.3";
      addonId = "tst-lock-tree-collapsed@piro.sakura.ne.jp";
      url = "https://addons.mozilla.org/firefox/downloads/file/4259052/tst_lock_tree_collapsed-1.4.3.xpi";
      sha256 = "d7e25f5407ca1b9e57d3eca88fd9e7762805ed27c306377c5b8afc7f2570f796";
      meta = with lib;
      {
        homepage = "https://github.com/piroor/tst-lock-tree-collapsed";
        description = "Provides ability to lock trees in Tree Style Tab  as collapsed.";
        license = licenses.mpl20;
        mozPermissions = [ "menus" "tabs" "sessions" "storage" ];
        platforms = platforms.all;
      };
    };
    "tst-more-tree-commands" = buildMozillaXpiAddon {
      pname = "tst-more-tree-commands";
      version = "1.5.1";
      addonId = "tst-more-tree-commands@piro.sakura.ne.jp";
      url = "https://addons.mozilla.org/firefox/downloads/file/4255633/tst_more_tree_commands-1.5.1.xpi";
      sha256 = "698bb52891454c18af3ebf4803546f18d990206d099f4f3721a1e65c91120fca";
      meta = with lib;
      {
        description = "Provides extra tree manipulation commands for Tree Style Tab.";
        license = licenses.mpl20;
        mozPermissions = [ "menus" "tabs" "storage" ];
        platforms = platforms.all;
      };
    };
    "tst-tab-search" = buildMozillaXpiAddon {
      pname = "tst-tab-search";
      version = "0.0.7";
      addonId = "@tst-search";
      url = "https://addons.mozilla.org/firefox/downloads/file/4145356/tst_search-0.0.7.xpi";
      sha256 = "5979b6ebc694ed1e62d27fec8f750dcb7f09ca393a4ce8ca552d56b7e7241bef";
      meta = with lib;
      {
        homepage = "https://github.com/NiklasGollenstede/tst-search#readme";
        description = "Search for or filter the Tabs in TST's sidebar, and quickly find and activate them.";
        license = licenses.mpl20;
        mozPermissions = [ "storage" "notifications" "tabs" ];
        platforms = platforms.all;
      };
    };
    "tst-wheel-and-double" = buildMozillaXpiAddon {
      pname = "tst-wheel-and-double";
      version = "1.6";
      addonId = "tst-wheel_and_double@dontpokebadgers.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5234778/tree_style_tab_mouse_wheel-1.6.xpi";
      sha256 = "d6271062014bcd87266f3f33cffba25459dca6d8663de784106bb9077110a760";
      meta = with lib;
      {
        homepage = "https://github.com/joshuacant/";
        description = "This add-on requires Tree Style Tab. It extends Tree Style Tab to allow tab changing by mouse wheel scrolling and reloading a tab when double clicking it.";
        license = licenses.mpl20;
        mozPermissions = [ "storage" ];
        platforms = platforms.all;
      };
    };
    "ttv-lol-pro" = buildMozillaXpiAddon {
      pname = "ttv-lol-pro";
      version = "2.6.3";
      addonId = "{76ef94a4-e3d0-4c6f-961a-d38a429a332b}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5324497/ttv_lol_pro-2.6.3.xpi";
      sha256 = "acfd2fa476c71a805e7b81f22b2703218f5024e2338e48ad87c64a3f937f5a3d";
      meta = with lib;
      {
        homepage = "https://github.com/younesaassila/ttv-lol-pro";
        description = "TTV LOL PRO removes most livestream ads from Twitch.";
        license = licenses.gpl3;
        mozPermissions = [
          "proxy"
          "storage"
          "webRequest"
          "webRequestBlocking"
          "https://*.live-video.net/*"
          "https://*.ttvnw.net/*"
          "https://*.twitch.tv/*"
          "https://perfprod.com/ttvlolpro/telemetry"
          "https://www.twitch.tv/*"
          "https://m.twitch.tv/*"
        ];
        platforms = platforms.all;
      };
    };
    "tubearchivist-companion" = buildMozillaXpiAddon {
      pname = "tubearchivist-companion";
      version = "0.5.0";
      addonId = "{08f0f80f-2b26-4809-9267-287a5bdda2da}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4808129/tubearchivist_companion-0.5.0.xpi";
      sha256 = "66f01c45bc67943bfcc2a6ec27aff95fc550304f21a363da98bad8ef2d982d6f";
      meta = with lib;
      {
        homepage = "https://github.com/tubearchivist/browser-extension";
        description = "Interact with your selfhosted TA server.";
        license = licenses.gpl3;
        mozPermissions = [
          "storage"
          "cookies"
          "https://*.youtube.com/*"
          "https://www.youtube.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "tunnelbear-vpn-firefox" = buildMozillaXpiAddon {
      pname = "tunnelbear-vpn-firefox";
      version = "4.6.0";
      addonId = "browser@tunnelbear.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5416542/tunnelbear_vpn_firefox-4.6.0.xpi";
      sha256 = "54c858843736ac8ecaac668fde20a000ff2a1c93ff57df3fb3c81c07f78dacc8";
      meta = with lib;
      {
        homepage = "https://tunnelbear.com";
        description = "TunnelBear is a simple app that helps you browse the Internet privately and securely. TunnelBear changes your IP and protects your browsing data from online threats, letting you access your favorite websites and apps worldwide.";
        license = {
          shortName = "allrightsreserved";
          fullName = "All Rights Reserved";
          url = "https://en.wikipedia.org/w/index.php?title=All_rights_reserved&oldid=1101263186";
          free = false;
        };
        mozPermissions = [
          "proxy"
          "storage"
          "declarativeNetRequest"
          "webRequest"
          "privacy"
          "webRequestBlocking"
        ];
        platforms = platforms.all;
      };
    };
    "tweaks-for-youtube" = buildMozillaXpiAddon {
      pname = "tweaks-for-youtube";
      version = "3.94.0";
      addonId = "{84c8edb0-65ca-43a5-bc53-0e80f41486e1}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5148767/tweaks_for_youtube-3.94.0.xpi";
      sha256 = "51d3f71e04c43c67e56f05ac56c0191c893d3903d96daae6ea45f0ff7b04a302";
      meta = with lib;
      {
        description = "Seek, navigate chapters, control volume, speed, and more with mouse and keyboard shortcuts. Adjust player controls, progress bar, subtitles, process audio, show playlist duration, take video snapshot, set initial volume, speed, resolution, and more.";
        license = {
          shortName = "allrightsreserved";
          fullName = "All Rights Reserved";
          url = "https://en.wikipedia.org/w/index.php?title=All_rights_reserved&oldid=1101263186";
          free = false;
        };
        mozPermissions = [
          "contextMenus"
          "storage"
          "*://www.youtube.com/*"
          "*://www.youtube-nocookie.com/*"
          "*://youtube.googleapis.com/*"
          "*://music.youtube.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "twitch-auto-points" = buildMozillaXpiAddon {
      pname = "twitch-auto-points";
      version = "1.3.2";
      addonId = "{076d8ebb-5df6-48e0-a619-99315c395644}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4742373/twitch_auto_points-1.3.2.xpi";
      sha256 = "ca8f168344c768c2f6cba637f5d6d4b4d7a6bec19d5ba3240c553eeefebaf332";
      meta = with lib;
      {
        homepage = "https://github.com/Spring3/twitch-auto-points";
        description = "Automatic twitch channel points collection. Click on the icon to disable the extension (becomes grey). If the icon is colorful, it means it's working. Wait for the collect points button to appear on the screen and see it being automatically claimed.";
        license = licenses.gpl3;
        mozPermissions = [ "activeTab" "storage" "tabs" "*://*.twitch.tv/*" ];
        platforms = platforms.all;
      };
    };
    "twitch_5" = buildMozillaXpiAddon {
      pname = "twitch_5";
      version = "2026.6.21";
      addonId = "twitch5@coolcmd";
      url = "https://addons.mozilla.org/firefox/downloads/file/4861170/twitch_5-2026.6.21.xpi";
      sha256 = "2658e9f391a922141c2602ef0feac48a30b358fbfc46e31874d0ae7b9aaabcab";
      meta = with lib;
      {
        description = "Alternate player of live broadcasts for Twitch.tv website.";
        license = licenses.bsd3;
        mozPermissions = [
          "storage"
          "cookies"
          "webRequest"
          "webRequestBlocking"
          "clipboardWrite"
          "*://*.twitch.tv/*"
          "*://*.twitchcdn.net/*"
          "*://*.ttvnw.net/*"
          "*://*.jtvnw.net/*"
          "*://*.live-video.net/*"
          "*://*.akamaized.net/*"
          "*://*.cloudfront.net/*"
          "https://www.twitch.tv/*"
          "https://m.twitch.tv/*"
        ];
        platforms = platforms.all;
      };
    };
    "ublacklist" = buildMozillaXpiAddon {
      pname = "ublacklist";
      version = "10.1.4";
      addonId = "@ublacklist";
      url = "https://addons.mozilla.org/firefox/downloads/file/5497010/ublacklist-10.1.4.xpi";
      sha256 = "6a085ede522e7e63dfd149f6bb9afc7709daa75f2f06fa20003184a4b967608b";
      meta = with lib;
      {
        homepage = "https://ublacklist.github.io/";
        description = "Blocks sites you specify from appearing in Google search results";
        license = licenses.mit;
        mozPermissions = [
          "activeTab"
          "alarms"
          "declarativeNetRequestWithHostAccess"
          "identity"
          "scripting"
          "storage"
          "unlimitedStorage"
          "https://www.google.com/search?*"
          "https://www.google.ad/search?*"
          "https://www.google.ae/search?*"
          "https://www.google.com.af/search?*"
          "https://www.google.com.ag/search?*"
          "https://www.google.com.ai/search?*"
          "https://www.google.al/search?*"
          "https://www.google.am/search?*"
          "https://www.google.co.ao/search?*"
          "https://www.google.com.ar/search?*"
          "https://www.google.as/search?*"
          "https://www.google.at/search?*"
          "https://www.google.com.au/search?*"
          "https://www.google.az/search?*"
          "https://www.google.ba/search?*"
          "https://www.google.com.bd/search?*"
          "https://www.google.be/search?*"
          "https://www.google.bf/search?*"
          "https://www.google.bg/search?*"
          "https://www.google.com.bh/search?*"
          "https://www.google.bi/search?*"
          "https://www.google.bj/search?*"
          "https://www.google.com.bn/search?*"
          "https://www.google.com.bo/search?*"
          "https://www.google.com.br/search?*"
          "https://www.google.bs/search?*"
          "https://www.google.bt/search?*"
          "https://www.google.co.bw/search?*"
          "https://www.google.by/search?*"
          "https://www.google.com.bz/search?*"
          "https://www.google.ca/search?*"
          "https://www.google.cd/search?*"
          "https://www.google.cf/search?*"
          "https://www.google.cg/search?*"
          "https://www.google.ch/search?*"
          "https://www.google.ci/search?*"
          "https://www.google.co.ck/search?*"
          "https://www.google.cl/search?*"
          "https://www.google.cm/search?*"
          "https://www.google.cn/search?*"
          "https://www.google.com.co/search?*"
          "https://www.google.co.cr/search?*"
          "https://www.google.com.cu/search?*"
          "https://www.google.cv/search?*"
          "https://www.google.com.cy/search?*"
          "https://www.google.cz/search?*"
          "https://www.google.de/search?*"
          "https://www.google.dj/search?*"
          "https://www.google.dk/search?*"
          "https://www.google.dm/search?*"
          "https://www.google.com.do/search?*"
          "https://www.google.dz/search?*"
          "https://www.google.com.ec/search?*"
          "https://www.google.ee/search?*"
          "https://www.google.com.eg/search?*"
          "https://www.google.es/search?*"
          "https://www.google.com.et/search?*"
          "https://www.google.fi/search?*"
          "https://www.google.com.fj/search?*"
          "https://www.google.fm/search?*"
          "https://www.google.fr/search?*"
          "https://www.google.ga/search?*"
          "https://www.google.ge/search?*"
          "https://www.google.gg/search?*"
          "https://www.google.com.gh/search?*"
          "https://www.google.com.gi/search?*"
          "https://www.google.gl/search?*"
          "https://www.google.gm/search?*"
          "https://www.google.gp/search?*"
          "https://www.google.gr/search?*"
          "https://www.google.com.gt/search?*"
          "https://www.google.gy/search?*"
          "https://www.google.com.hk/search?*"
          "https://www.google.hn/search?*"
          "https://www.google.hr/search?*"
          "https://www.google.ht/search?*"
          "https://www.google.hu/search?*"
          "https://www.google.co.id/search?*"
          "https://www.google.ie/search?*"
          "https://www.google.co.il/search?*"
          "https://www.google.im/search?*"
          "https://www.google.co.in/search?*"
          "https://www.google.iq/search?*"
          "https://www.google.is/search?*"
          "https://www.google.it/search?*"
          "https://www.google.je/search?*"
          "https://www.google.com.jm/search?*"
          "https://www.google.jo/search?*"
          "https://www.google.co.jp/search?*"
          "https://www.google.co.ke/search?*"
          "https://www.google.com.kh/search?*"
          "https://www.google.ki/search?*"
          "https://www.google.kg/search?*"
          "https://www.google.co.kr/search?*"
          "https://www.google.com.kw/search?*"
          "https://www.google.kz/search?*"
          "https://www.google.la/search?*"
          "https://www.google.com.lb/search?*"
          "https://www.google.li/search?*"
          "https://www.google.lk/search?*"
          "https://www.google.co.ls/search?*"
          "https://www.google.lt/search?*"
          "https://www.google.lu/search?*"
          "https://www.google.lv/search?*"
          "https://www.google.com.ly/search?*"
          "https://www.google.co.ma/search?*"
          "https://www.google.md/search?*"
          "https://www.google.me/search?*"
          "https://www.google.mg/search?*"
          "https://www.google.mk/search?*"
          "https://www.google.ml/search?*"
          "https://www.google.com.mm/search?*"
          "https://www.google.mn/search?*"
          "https://www.google.ms/search?*"
          "https://www.google.com.mt/search?*"
          "https://www.google.mu/search?*"
          "https://www.google.mv/search?*"
          "https://www.google.mw/search?*"
          "https://www.google.com.mx/search?*"
          "https://www.google.com.my/search?*"
          "https://www.google.co.mz/search?*"
          "https://www.google.com.na/search?*"
          "https://www.google.com.nf/search?*"
          "https://www.google.com.ng/search?*"
          "https://www.google.com.ni/search?*"
          "https://www.google.ne/search?*"
          "https://www.google.nl/search?*"
          "https://www.google.no/search?*"
          "https://www.google.com.np/search?*"
          "https://www.google.nr/search?*"
          "https://www.google.nu/search?*"
          "https://www.google.co.nz/search?*"
          "https://www.google.com.om/search?*"
          "https://www.google.com.pa/search?*"
          "https://www.google.com.pe/search?*"
          "https://www.google.com.pg/search?*"
          "https://www.google.com.ph/search?*"
          "https://www.google.com.pk/search?*"
          "https://www.google.pl/search?*"
          "https://www.google.pn/search?*"
          "https://www.google.com.pr/search?*"
          "https://www.google.ps/search?*"
          "https://www.google.pt/search?*"
          "https://www.google.com.py/search?*"
          "https://www.google.com.qa/search?*"
          "https://www.google.ro/search?*"
          "https://www.google.ru/search?*"
          "https://www.google.rw/search?*"
          "https://www.google.com.sa/search?*"
          "https://www.google.com.sb/search?*"
          "https://www.google.sc/search?*"
          "https://www.google.se/search?*"
          "https://www.google.com.sg/search?*"
          "https://www.google.sh/search?*"
          "https://www.google.si/search?*"
          "https://www.google.sk/search?*"
          "https://www.google.com.sl/search?*"
          "https://www.google.sn/search?*"
          "https://www.google.so/search?*"
          "https://www.google.sm/search?*"
          "https://www.google.sr/search?*"
          "https://www.google.st/search?*"
          "https://www.google.com.sv/search?*"
          "https://www.google.td/search?*"
          "https://www.google.tg/search?*"
          "https://www.google.co.th/search?*"
          "https://www.google.com.tj/search?*"
          "https://www.google.tk/search?*"
          "https://www.google.tl/search?*"
          "https://www.google.tm/search?*"
          "https://www.google.tn/search?*"
          "https://www.google.to/search?*"
          "https://www.google.com.tr/search?*"
          "https://www.google.tt/search?*"
          "https://www.google.com.tw/search?*"
          "https://www.google.co.tz/search?*"
          "https://www.google.com.ua/search?*"
          "https://www.google.co.ug/search?*"
          "https://www.google.co.uk/search?*"
          "https://www.google.com.uy/search?*"
          "https://www.google.co.uz/search?*"
          "https://www.google.com.vc/search?*"
          "https://www.google.co.ve/search?*"
          "https://www.google.vg/search?*"
          "https://www.google.co.vi/search?*"
          "https://www.google.com.vn/search?*"
          "https://www.google.vu/search?*"
          "https://www.google.ws/search?*"
          "https://www.google.rs/search?*"
          "https://www.google.co.za/search?*"
          "https://www.google.co.zm/search?*"
          "https://www.google.co.zw/search?*"
          "https://www.google.cat/search?*"
        ];
        platforms = platforms.all;
      };
    };
    "ublock-origin" = buildMozillaXpiAddon {
      pname = "ublock-origin";
      version = "1.78.2";
      addonId = "uBlock0@raymondhill.net";
      url = "https://addons.mozilla.org/firefox/downloads/file/5456990/ublock_origin-1.78.2.xpi";
      sha256 = "8e2ab7a53250b3543318fe5bf98c5017333296b5d24d6070add67142818d10fe";
      meta = with lib;
      {
        homepage = "https://github.com/gorhill/uBlock#ublock-origin";
        description = "Finally, an efficient wide-spectrum content blocker. Easy on CPU and memory.";
        license = licenses.gpl3;
        mozPermissions = [
          "alarms"
          "dns"
          "menus"
          "privacy"
          "publicSuffix"
          "storage"
          "tabs"
          "unlimitedStorage"
          "webNavigation"
          "webRequest"
          "webRequestBlocking"
          "<all_urls>"
          "http://*/*"
          "https://*/*"
          "file://*/*"
          "https://easylist.to/*"
          "https://*.fanboy.co.nz/*"
          "https://filterlists.com/*"
          "https://forums.lanik.us/*"
          "https://github.com/*"
          "https://*.github.io/*"
          "https://github.com/uBlockOrigin/*"
          "https://ublockorigin.github.io/*"
          "https://*.reddit.com/r/uBlockOrigin/*"
        ];
        platforms = platforms.all;
      };
    };
    "ublock-origin-lite" = buildMozillaXpiAddon {
      pname = "ublock-origin-lite";
      version = "2027.101.1756";
      addonId = "uBOLiteRedux@raymondhill.net";
      url = "https://addons.mozilla.org/firefox/downloads/file/5510684/ublock_origin_lite-2027.101.1756.xpi";
      sha256 = "da6ab338f8b2b36124b60baf25b1d4b0ec4b1f1454e9b60ee331948e95600031";
      meta = with lib;
      {
        homepage = "https://github.com/uBlockOrigin/uBOL-home";
        description = "An efficient content blocker. Blocks ads, trackers, miners, and more immediately upon installation.";
        license = licenses.gpl3;
        mozPermissions = [
          "activeTab"
          "alarms"
          "declarativeNetRequest"
          "scripting"
          "storage"
          "unlimitedStorage"
        ];
        platforms = platforms.all;
      };
    };
    "ubo-scope" = buildMozillaXpiAddon {
      pname = "ubo-scope";
      version = "1.5.1";
      addonId = "uBO-Scope@raymondhill.net";
      url = "https://addons.mozilla.org/firefox/downloads/file/5058651/ubo_scope-1.5.1.xpi";
      sha256 = "1524dfc4a0ba0a8ab29e2819b99e1950759700647ea01dd79e14b3960e21fa78";
      meta = with lib;
      {
        homepage = "https://github.com/gorhill/uBO-Scope";
        description = "A tool to measure your 3rd-party exposure score for web sites you visit.";
        license = licenses.gpl3;
        mozPermissions = [
          "activeTab"
          "scripting"
          "storage"
          "webNavigation"
          "webRequest"
        ];
        platforms = platforms.all;
      };
    };
    "ukrainian-dictionary" = buildMozillaXpiAddon {
      pname = "ukrainian-dictionary";
      version = "6.8.6";
      addonId = "uk-ua@dictionaries.addons.mozilla.org";
      url = "https://addons.mozilla.org/firefox/downloads/file/5042236/ukrainian_dictionary-6.8.6.xpi";
      sha256 = "8cb4f0b87951e6b2612484011a5849dc7c45fcb8415ddd52492b5a69e62720b9";
      meta = with lib;
      {
        homepage = "https://github.com/brown-uk/dict_uk";
        description = "Ukrainian (uk-UA) spellchecking dictionary";
        license = licenses.mpl11;
        mozPermissions = [];
        platforms = platforms.all;
      };
    };
    "umatrix" = buildMozillaXpiAddon {
      pname = "umatrix";
      version = "1.4.4";
      addonId = "uMatrix@raymondhill.net";
      url = "https://addons.mozilla.org/firefox/downloads/file/3812704/umatrix-1.4.4.xpi";
      sha256 = "1de172b1d82de28c334834f7b0eaece0b503f59e62cfc0ccf23222b8f2cb88e5";
      meta = with lib;
      {
        homepage = "https://github.com/gorhill/uMatrix";
        description = "Point &amp; click to forbid/allow any class of requests made by your browser. Use it to block scripts, iframes, ads, facebook, etc.";
        license = licenses.gpl3;
        mozPermissions = [
          "browsingData"
          "cookies"
          "privacy"
          "storage"
          "tabs"
          "webNavigation"
          "webRequest"
          "webRequestBlocking"
          "<all_urls>"
          "http://*/*"
          "https://*/*"
        ];
        platforms = platforms.all;
      };
    };
    "undoclosetabbutton" = buildMozillaXpiAddon {
      pname = "undoclosetabbutton";
      version = "8.1.1";
      addonId = "{4853d046-c5a3-436b-bc36-220fd935ee1d}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5169497/undoclosetabbutton-8.1.1.xpi";
      sha256 = "57ce71a53686083960b8c0c66b1b983445c77b51cb55e2f0ea1ac0338d3e0d07";
      meta = with lib;
      {
        homepage = "https://github.com/M-Reimer/undoclosetab";
        description = "Allows you to restore the tab you just closed with a single click—plus it can offer a list of recently closed tabs within a convenient context menu.";
        license = licenses.gpl3;
        mozPermissions = [ "menus" "tabs" "sessions" "storage" "theme" ];
        platforms = platforms.all;
      };
    };
    "unofficial-saladict-popup-dictionary" = buildMozillaXpiAddon {
      pname = "unofficial-saladict-popup-dictionary";
      version = "7.20.0";
      addonId = "UNOFFICIAL_ext-saladict_whycantI_reusethisID@imayx.top";
      url = "https://addons.mozilla.org/firefox/downloads/file/4212328/2826049-7.20.0.xpi";
      sha256 = "e75280776ee8b2d126a1db4451d2075695b0babe932e63b622e40a80fbedaa66";
      meta = with lib;
      {
        homepage = "https://g.imayx.top/UNOFFICIAL_saladict/";
        description = "Saladict is an all-in-one professional pop-up dictionary and page translator which supports multiple search modes, page translations, new word notebook and PDF selection searching. This distribution is UNOFFICIAL. Remove it if you don't trust it.";
        license = licenses.mit;
        mozPermissions = [
          "<all_urls>"
          "alarms"
          "contextMenus"
          "cookies"
          "notifications"
          "storage"
          "tabs"
          "unlimitedStorage"
          "webRequest"
          "webRequestBlocking"
        ];
        platforms = platforms.all;
      };
    };
    "unpaywall" = buildMozillaXpiAddon {
      pname = "unpaywall";
      version = "3.98";
      addonId = "{f209234a-76f0-4735-9920-eb62507a54cd}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3816853/unpaywall-3.98.xpi";
      sha256 = "6893bea86d3c4ed7f1100bf0e173591b526a062f4ddd7be13c30a54573c797fb";
      meta = with lib;
      {
        homepage = "https://unpaywall.org/products/extension";
        description = "Get free text of research papers as you browse, using Unpaywall's index of ten million legal, open-access articles.";
        license = licenses.mit;
        mozPermissions = [ "*://*.oadoi.org/*" "storage" "<all_urls>" ];
        platforms = platforms.all;
      };
    };
    "untrap-for-youtube" = buildMozillaXpiAddon {
      pname = "untrap-for-youtube";
      version = "12.4";
      addonId = "{2662ff67-b302-4363-95f3-b050218bd72c}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5163656/untrap_for_youtube-12.4.xpi";
      sha256 = "81a67343e57f5e13054f327982e69ae9ef1bb91c84a9b404356fd0f992d231b9";
      meta = with lib;
      {
        homepage = "http://untrap.app";
        description = "Summarize YouTube videos with AI and Hide Distractions: shorts, ads, comments, related, suggestions, and more.";
        license = {
          shortName = "allrightsreserved";
          fullName = "All Rights Reserved";
          url = "https://en.wikipedia.org/w/index.php?title=All_rights_reserved&oldid=1101263186";
          free = false;
        };
        mozPermissions = [
          "storage"
          "activeTab"
          "management"
          "alarms"
          "scripting"
          "*://www.youtube.com/*"
          "*://m.youtube.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "unwanted-twitch" = buildMozillaXpiAddon {
      pname = "unwanted-twitch";
      version = "25.11.7";
      addonId = "unwanted@twitch.tv";
      url = "https://addons.mozilla.org/firefox/downloads/file/4614984/unwanted_twitch-25.11.7.xpi";
      sha256 = "0b2eed050909e632d96ae7e76597c765a61756ed2f1553846336dc853b482dfc";
      meta = with lib;
      {
        homepage = "https://github.com/kwaschny/unwanted-twitch";
        description = "Hide unwanted streams, games, categories, channels and tags on: twitch.tv";
        license = licenses.mit;
        mozPermissions = [ "storage" "https://www.twitch.tv/*" ];
        platforms = platforms.all;
      };
    };
    "uppity" = buildMozillaXpiAddon {
      pname = "uppity";
      version = "2.3.2";
      addonId = "{16cbd87c-eb99-4f5c-9825-83cf13ab7ff8}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5145920/uppity-2.3.2.xpi";
      sha256 = "f28b9d219fdc4a2dfbcb68432376e45e4d6c322c1ca7178fea316f52755211e2";
      meta = with lib;
      {
        homepage = "https://github.com/arantius/uppity";
        description = "Navigate up one level (directory).  It will remove an in-page anchor, the querystring, the file, and the last directory in that order, whichever is first found...";
        license = licenses.mit;
        mozPermissions = [ "activeTab" "tabs" "webNavigation" ];
        platforms = platforms.all;
      };
    };
    "user-agent-string-switcher" = buildMozillaXpiAddon {
      pname = "user-agent-string-switcher";
      version = "0.7.3";
      addonId = "{a6c4a591-f1b2-4f03-b3ff-767e5bedf4e7}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5275336/user_agent_string_switcher-0.7.3.xpi";
      sha256 = "b2bcfc9a754231a1ac2fdef5452127a8c3ea774f2f3fa5c22b8e485b25009c5c";
      meta = with lib;
      {
        homepage = "https://webextension.org/listing/useragent-switcher.html";
        description = "Spoof websites trying to gather information about your web navigation—like your browser type and operating system—to deliver distinct content you may not want.";
        license = licenses.mpl20;
        mozPermissions = [
          "storage"
          "contextMenus"
          "scripting"
          "declarativeNetRequestWithHostAccess"
          "webRequest"
        ];
        platforms = platforms.all;
      };
    };
    "userchrome-toggle" = buildMozillaXpiAddon {
      pname = "userchrome-toggle";
      version = "1.2";
      addonId = "userchrome-toggle@joolee.nl";
      url = "https://addons.mozilla.org/firefox/downloads/file/3912447/userchrome_toggle-1.2.xpi";
      sha256 = "b8b87be8c67e0538536e9482a80a8536b081aed7a7c8bcb4387fdc4f97705c8d";
      meta = with lib;
      {
        description = "This extension allows you to toggle userchrome.css styles on-the-fly with buttons and hotkeys.";
        license = licenses.mit;
        mozPermissions = [ "notifications" "storage" ];
        platforms = platforms.all;
      };
    };
    "userchrome-toggle-extended" = buildMozillaXpiAddon {
      pname = "userchrome-toggle-extended";
      version = "2.0.1";
      addonId = "userchrome-toggle-extended@n2ezr.ru";
      url = "https://addons.mozilla.org/firefox/downloads/file/4341014/userchrome_toggle_extended-2.0.1.xpi";
      sha256 = "3f5be2684284c0b79aaad0f70872a87f21a9a1329a5eaf8e60090e6f0e6a741d";
      meta = with lib;
      {
        description = "This extension allows you to toggle userchrome.css styles on-the-fly with buttons and hotkeys. You'll be able to switch up to six styles";
        license = licenses.mpl20;
        mozPermissions = [ "storage" ];
        platforms = platforms.all;
      };
    };
    "v2ex-polish" = buildMozillaXpiAddon {
      pname = "v2ex-polish";
      version = "2.5.18";
      addonId = "leokudev@gmail.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5309374/v2ex_polish-2.5.18.xpi";
      sha256 = "6e6bdff6d0c0b35a0f20fc5435f483c4056375fcd8bb99e7f7fa14d7befa0366";
      meta = with lib;
      {
        description = "专为 V2EX 用户设计，提供了丰富的扩展功能。";
        license = licenses.mpl20;
        mozPermissions = [
          "scripting"
          "contextMenus"
          "storage"
          "alarms"
          "https://v2ex.com/*"
          "https://www.v2ex.com/*"
          "https://cn.v2ex.com/*"
          "https://jp.v2ex.com/*"
          "https://de.v2ex.com/*"
          "https://us.v2ex.com/*"
          "https://hk.v2ex.com/*"
          "https://global.v2ex.com/*"
          "https://fast.v2ex.com/*"
          "https://s.v2ex.com/*"
          "https://origin.v2ex.com/*"
          "https://edge.v2ex.com/*"
          "https://staging.v2ex.com/*"
          "https://global.v2ex.co/*"
          "https://v2ex.com/mission/daily"
          "https://v2ex.com/mission/daily/*"
          "https://www.v2ex.com/mission/daily"
          "https://www.v2ex.com/mission/daily/*"
          "https://cn.v2ex.com/mission/daily"
          "https://cn.v2ex.com/mission/daily/*"
          "https://jp.v2ex.com/mission/daily"
          "https://jp.v2ex.com/mission/daily/*"
          "https://de.v2ex.com/mission/daily"
          "https://de.v2ex.com/mission/daily/*"
          "https://us.v2ex.com/mission/daily"
          "https://us.v2ex.com/mission/daily/*"
          "https://hk.v2ex.com/mission/daily"
          "https://hk.v2ex.com/mission/daily/*"
          "https://global.v2ex.com/mission/daily"
          "https://global.v2ex.com/mission/daily/*"
          "https://fast.v2ex.com/mission/daily"
          "https://fast.v2ex.com/mission/daily/*"
          "https://s.v2ex.com/mission/daily"
          "https://s.v2ex.com/mission/daily/*"
          "https://origin.v2ex.com/mission/daily"
          "https://origin.v2ex.com/mission/daily/*"
          "https://edge.v2ex.com/mission/daily"
          "https://edge.v2ex.com/mission/daily/*"
          "https://staging.v2ex.com/mission/daily"
          "https://staging.v2ex.com/mission/daily/*"
          "https://global.v2ex.co/mission/daily"
          "https://global.v2ex.co/mission/daily/*"
          "https://v2ex.com/t/*"
          "https://www.v2ex.com/t/*"
          "https://cn.v2ex.com/t/*"
          "https://jp.v2ex.com/t/*"
          "https://de.v2ex.com/t/*"
          "https://us.v2ex.com/t/*"
          "https://hk.v2ex.com/t/*"
          "https://global.v2ex.com/t/*"
          "https://fast.v2ex.com/t/*"
          "https://s.v2ex.com/t/*"
          "https://origin.v2ex.com/t/*"
          "https://edge.v2ex.com/t/*"
          "https://staging.v2ex.com/t/*"
          "https://global.v2ex.co/t/*"
          "https://v2ex.com/write/*"
          "https://v2ex.com/write?*"
          "https://www.v2ex.com/write/*"
          "https://www.v2ex.com/write?*"
          "https://cn.v2ex.com/write/*"
          "https://cn.v2ex.com/write?*"
          "https://jp.v2ex.com/write/*"
          "https://jp.v2ex.com/write?*"
          "https://de.v2ex.com/write/*"
          "https://de.v2ex.com/write?*"
          "https://us.v2ex.com/write/*"
          "https://us.v2ex.com/write?*"
          "https://hk.v2ex.com/write/*"
          "https://hk.v2ex.com/write?*"
          "https://global.v2ex.com/write/*"
          "https://global.v2ex.com/write?*"
          "https://fast.v2ex.com/write/*"
          "https://fast.v2ex.com/write?*"
          "https://s.v2ex.com/write/*"
          "https://s.v2ex.com/write?*"
          "https://origin.v2ex.com/write/*"
          "https://origin.v2ex.com/write?*"
          "https://edge.v2ex.com/write/*"
          "https://edge.v2ex.com/write?*"
          "https://staging.v2ex.com/write/*"
          "https://staging.v2ex.com/write?*"
          "https://global.v2ex.co/write/*"
          "https://global.v2ex.co/write?*"
          "https://v2ex.com/member/*"
          "https://www.v2ex.com/member/*"
          "https://cn.v2ex.com/member/*"
          "https://jp.v2ex.com/member/*"
          "https://de.v2ex.com/member/*"
          "https://us.v2ex.com/member/*"
          "https://hk.v2ex.com/member/*"
          "https://global.v2ex.com/member/*"
          "https://fast.v2ex.com/member/*"
          "https://s.v2ex.com/member/*"
          "https://origin.v2ex.com/member/*"
          "https://edge.v2ex.com/member/*"
          "https://staging.v2ex.com/member/*"
          "https://global.v2ex.co/member/*"
          "https://v2ex.com/settings/*"
          "https://v2ex.com/settings?*"
          "https://www.v2ex.com/settings/*"
          "https://www.v2ex.com/settings?*"
          "https://cn.v2ex.com/settings/*"
          "https://cn.v2ex.com/settings?*"
          "https://jp.v2ex.com/settings/*"
          "https://jp.v2ex.com/settings?*"
          "https://de.v2ex.com/settings/*"
          "https://de.v2ex.com/settings?*"
          "https://us.v2ex.com/settings/*"
          "https://us.v2ex.com/settings?*"
          "https://hk.v2ex.com/settings/*"
          "https://hk.v2ex.com/settings?*"
          "https://global.v2ex.com/settings/*"
          "https://global.v2ex.com/settings?*"
          "https://fast.v2ex.com/settings/*"
          "https://fast.v2ex.com/settings?*"
          "https://s.v2ex.com/settings/*"
          "https://s.v2ex.com/settings?*"
          "https://origin.v2ex.com/settings/*"
          "https://origin.v2ex.com/settings?*"
          "https://edge.v2ex.com/settings/*"
          "https://edge.v2ex.com/settings?*"
          "https://staging.v2ex.com/settings/*"
          "https://staging.v2ex.com/settings?*"
          "https://global.v2ex.co/settings/*"
          "https://global.v2ex.co/settings?*"
          "https://v2ex.com/notifications/*"
          "https://v2ex.com/notifications?*"
          "https://www.v2ex.com/notifications/*"
          "https://www.v2ex.com/notifications?*"
          "https://cn.v2ex.com/notifications/*"
          "https://cn.v2ex.com/notifications?*"
          "https://jp.v2ex.com/notifications/*"
          "https://jp.v2ex.com/notifications?*"
          "https://de.v2ex.com/notifications/*"
          "https://de.v2ex.com/notifications?*"
          "https://us.v2ex.com/notifications/*"
          "https://us.v2ex.com/notifications?*"
          "https://hk.v2ex.com/notifications/*"
          "https://hk.v2ex.com/notifications?*"
          "https://global.v2ex.com/notifications/*"
          "https://global.v2ex.com/notifications?*"
          "https://fast.v2ex.com/notifications/*"
          "https://fast.v2ex.com/notifications?*"
          "https://s.v2ex.com/notifications/*"
          "https://s.v2ex.com/notifications?*"
          "https://origin.v2ex.com/notifications/*"
          "https://origin.v2ex.com/notifications?*"
          "https://edge.v2ex.com/notifications/*"
          "https://edge.v2ex.com/notifications?*"
          "https://staging.v2ex.com/notifications/*"
          "https://staging.v2ex.com/notifications?*"
          "https://global.v2ex.co/notifications/*"
          "https://global.v2ex.co/notifications?*"
          "https://v2ex.com/go/*"
          "https://www.v2ex.com/go/*"
          "https://cn.v2ex.com/go/*"
          "https://jp.v2ex.com/go/*"
          "https://de.v2ex.com/go/*"
          "https://us.v2ex.com/go/*"
          "https://hk.v2ex.com/go/*"
          "https://global.v2ex.com/go/*"
          "https://fast.v2ex.com/go/*"
          "https://s.v2ex.com/go/*"
          "https://origin.v2ex.com/go/*"
          "https://edge.v2ex.com/go/*"
          "https://staging.v2ex.com/go/*"
          "https://global.v2ex.co/go/*"
        ];
        platforms = platforms.all;
      };
    };
    "varia-integrator" = buildMozillaXpiAddon {
      pname = "varia-integrator";
      version = "1.5.7";
      addonId = "giantpinkrobots@protonmail.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5332400/varia_integrator-1.5.7.xpi";
      sha256 = "aacb4e000cdce9c56ab76cbdf1b4af4c183f1d73337956f12af78484771538c5";
      meta = with lib;
      {
        homepage = "https://giantpinkrobots.github.io/varia/";
        description = "Route all downloads to Varia if it's running.";
        license = licenses.mpl20;
        mozPermissions = [ "downloads" "storage" "tabs" "cookies" ];
        platforms = platforms.all;
      };
    };
    "video-downloadhelper" = buildMozillaXpiAddon {
      pname = "video-downloadhelper";
      version = "10.7.27.2";
      addonId = "{b9db16a4-6edc-47ec-a1f4-b86292ed211d}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5425583/video_downloadhelper-10.7.27.2.xpi";
      sha256 = "7eb4d628b7be3c78a2e74495389af88b26fd57133726ea9d3b8abff5451182f8";
      meta = with lib;
      {
        homepage = "https://www.downloadhelper.net/";
        description = "Download videos from the web. Easy, smart, no tracking.";
        license = {
          shortName = "vdh";
          fullName = "Custom License for Video DownloadHelper";
          url = "https://addons.mozilla.org/en-US/firefox/addon/video-downloadhelper/license/";
          free = false;
        };
        mozPermissions = [
          "tabs"
          "downloads"
          "webRequest"
          "webNavigation"
          "scripting"
          "declarativeNetRequest"
          "storage"
          "notifications"
          "contextMenus"
          "unlimitedStorage"
          "*://*.youtube.com/*"
          "*://*.vimeo.com/*"
          "*://*.facebook.com/*"
          "*://*.instagram.com/*"
          "*://*.threads.com/*"
          "*://*.ok.ru/*"
          "*://*.m.ok.ru/*"
          "*://*.vk.com/*"
          "*://*.vk.ru/*"
          "*://*.vkvideo.ru/*"
          "*://live.vkvideo.ru/*"
          "*://*.canva.com/*"
          "*://*.iq.com/*"
          "*://*.twitcasting.tv/*"
          "*://*.bilibili.tv/*"
          "*://*.bilibili.com/*"
          "*://*.taiav.com/*"
          "*://*.osmosis.org/*"
          "*://*.kick.com/*"
          "*://*.chaturbate.com/*"
          "*://*.chaturbate.eu/*"
          "*://*.chaturbate.global/*"
          "*://*.91porna.com/*"
          "*://*.9n6gyt.umydsfs.cc/*"
          "*://*.javrank.com/*"
          "*://*.sociofyme.com/*"
          "*://supjav.com/*"
          "https://downloadhelper.net/activate*"
          "https://app.downloadhelper.net/activate*"
          "https://v10.downloadhelper.net/activate*"
        ];
        platforms = platforms.all;
      };
    };
    "video-resumer" = buildMozillaXpiAddon {
      pname = "video-resumer";
      version = "1.2.4resigned1";
      addonId = "videoresumer@jetpack";
      url = "https://addons.mozilla.org/firefox/downloads/file/4270451/video_resumer-1.2.4resigned1.xpi";
      sha256 = "e098a3acb92dcefa9d751676aad728082a6973fefc801ea47b239a88a828bea1";
      meta = with lib;
      {
        description = "Automatically resumes YouTube videos from where you played them last. Without this extension, for example, when you click through YouTube videos, back and forth, they always start from the beginning.";
        license = {
          shortName = "video-resumer";
          fullName = "Custom License for Video Resumer";
          url = "https://addons.mozilla.org/en-US/firefox/addon/video-resumer/license/";
          free = false;
        };
        mozPermissions = [
          "storage"
          "unlimitedStorage"
          "alarms"
          "*://*.youtube.com/*"
          "*://*.youtube.com/embed/*"
          "*://*.youtube-nocookie.com/embed/*"
        ];
        platforms = platforms.all;
      };
    };
    "videospeed" = buildMozillaXpiAddon {
      pname = "videospeed";
      version = "0.6.3.3";
      addonId = "{7be2ba16-0f1e-4d93-9ebc-5164397477a9}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3756025/videospeed-0.6.3.3.xpi";
      sha256 = "dea225f3520dd92b5ab3ef30515f37fbd127aa191c7eb3fa2547d2deae52102a";
      meta = with lib;
      {
        homepage = "https://github.com/codebicycle/videospeed";
        description = "Speed up, slow down, advance and rewind any HTML5 video with quick shortcuts.";
        license = licenses.mit;
        mozPermissions = [ "storage" "http://*/*" "https://*/*" "file:///*" ];
        platforms = platforms.all;
      };
    };
    "view-image" = buildMozillaXpiAddon {
      pname = "view-image";
      version = "5.2.0";
      addonId = "{287dcf75-bec6-4eec-b4f6-71948a2eea29}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4309509/view_image-5.2.0.xpi";
      sha256 = "32c74f49a4f54f90e768946d44ae569948fd7b9b155a91b6c1a0a3f1ab1cc7eb";
      meta = with lib;
      {
        homepage = "https://github.com/bijij/ViewImage";
        description = "Re-implements the google image, \"View Image\" button.";
        license = licenses.mit;
        mozPermissions = [
          "storage"
          "*://*.google.com/*"
          "*://*.google.ad/*"
          "*://*.google.ae/*"
          "*://*.google.com.af/*"
          "*://*.google.com.ag/*"
          "*://*.google.al/*"
          "*://*.google.am/*"
          "*://*.google.co.ao/*"
          "*://*.google.com.ar/*"
          "*://*.google.as/*"
          "*://*.google.at/*"
          "*://*.google.com.au/*"
          "*://*.google.az/*"
          "*://*.google.ba/*"
          "*://*.google.com.bd/*"
          "*://*.google.be/*"
          "*://*.google.bf/*"
          "*://*.google.bg/*"
          "*://*.google.com.bh/*"
          "*://*.google.bi/*"
          "*://*.google.bj/*"
          "*://*.google.com.bn/*"
          "*://*.google.com.bo/*"
          "*://*.google.com.br/*"
          "*://*.google.bs/*"
          "*://*.google.bt/*"
          "*://*.google.co.bw/*"
          "*://*.google.by/*"
          "*://*.google.com.bz/*"
          "*://*.google.ca/*"
          "*://*.google.cd/*"
          "*://*.google.cf/*"
          "*://*.google.cg/*"
          "*://*.google.ch/*"
          "*://*.google.ci/*"
          "*://*.google.co.ck/*"
          "*://*.google.cl/*"
          "*://*.google.cm/*"
          "*://*.google.cn/*"
          "*://*.google.com.co/*"
          "*://*.google.co.cr/*"
          "*://*.google.com.cu/*"
          "*://*.google.cv/*"
          "*://*.google.com.cy/*"
          "*://*.google.cz/*"
          "*://*.google.de/*"
          "*://*.google.dj/*"
          "*://*.google.dk/*"
          "*://*.google.dm/*"
          "*://*.google.com.do/*"
          "*://*.google.dz/*"
          "*://*.google.com.ec/*"
          "*://*.google.ee/*"
          "*://*.google.com.eg/*"
          "*://*.google.es/*"
          "*://*.google.com.et/*"
          "*://*.google.fi/*"
          "*://*.google.com.fj/*"
          "*://*.google.fm/*"
          "*://*.google.fr/*"
          "*://*.google.ga/*"
          "*://*.google.ge/*"
          "*://*.google.gg/*"
          "*://*.google.com.gh/*"
          "*://*.google.com.gi/*"
          "*://*.google.gl/*"
          "*://*.google.gm/*"
          "*://*.google.gr/*"
          "*://*.google.com.gt/*"
          "*://*.google.gy/*"
          "*://*.google.com.hk/*"
          "*://*.google.hn/*"
          "*://*.google.hr/*"
          "*://*.google.ht/*"
          "*://*.google.hu/*"
          "*://*.google.co.id/*"
          "*://*.google.ie/*"
          "*://*.google.co.il/*"
          "*://*.google.im/*"
          "*://*.google.co.in/*"
          "*://*.google.iq/*"
          "*://*.google.is/*"
          "*://*.google.it/*"
          "*://*.google.je/*"
          "*://*.google.com.jm/*"
          "*://*.google.jo/*"
          "*://*.google.co.jp/*"
          "*://*.google.co.ke/*"
          "*://*.google.com.kh/*"
          "*://*.google.ki/*"
          "*://*.google.kg/*"
          "*://*.google.co.kr/*"
          "*://*.google.com.kw/*"
          "*://*.google.kz/*"
          "*://*.google.la/*"
          "*://*.google.com.lb/*"
          "*://*.google.li/*"
          "*://*.google.lk/*"
          "*://*.google.co.ls/*"
          "*://*.google.lt/*"
          "*://*.google.lu/*"
          "*://*.google.lv/*"
          "*://*.google.com.ly/*"
          "*://*.google.co.ma/*"
          "*://*.google.md/*"
          "*://*.google.me/*"
          "*://*.google.mg/*"
          "*://*.google.mk/*"
          "*://*.google.ml/*"
          "*://*.google.com.mm/*"
          "*://*.google.mn/*"
          "*://*.google.com.mt/*"
          "*://*.google.mu/*"
          "*://*.google.mv/*"
          "*://*.google.mw/*"
          "*://*.google.com.mx/*"
          "*://*.google.com.my/*"
          "*://*.google.co.mz/*"
          "*://*.google.com.na/*"
          "*://*.google.com.ng/*"
          "*://*.google.com.ni/*"
          "*://*.google.ne/*"
          "*://*.google.nl/*"
          "*://*.google.no/*"
          "*://*.google.com.np/*"
          "*://*.google.nr/*"
          "*://*.google.nu/*"
          "*://*.google.co.nz/*"
          "*://*.google.com.om/*"
          "*://*.google.com.pa/*"
          "*://*.google.com.pe/*"
          "*://*.google.com.pg/*"
          "*://*.google.com.ph/*"
          "*://*.google.com.pk/*"
          "*://*.google.pl/*"
          "*://*.google.pn/*"
          "*://*.google.com.pr/*"
          "*://*.google.ps/*"
          "*://*.google.pt/*"
          "*://*.google.com.py/*"
          "*://*.google.com.qa/*"
          "*://*.google.ro/*"
          "*://*.google.ru/*"
          "*://*.google.rw/*"
          "*://*.google.com.sa/*"
          "*://*.google.com.sb/*"
          "*://*.google.sc/*"
          "*://*.google.se/*"
          "*://*.google.com.sg/*"
          "*://*.google.sh/*"
          "*://*.google.si/*"
          "*://*.google.sk/*"
          "*://*.google.com.sl/*"
          "*://*.google.sn/*"
          "*://*.google.so/*"
          "*://*.google.sm/*"
          "*://*.google.sr/*"
          "*://*.google.st/*"
          "*://*.google.com.sv/*"
          "*://*.google.td/*"
          "*://*.google.tg/*"
          "*://*.google.co.th/*"
          "*://*.google.com.tj/*"
          "*://*.google.tl/*"
          "*://*.google.tm/*"
          "*://*.google.tn/*"
          "*://*.google.to/*"
          "*://*.google.com.tr/*"
          "*://*.google.tt/*"
          "*://*.google.com.tw/*"
          "*://*.google.co.tz/*"
          "*://*.google.com.ua/*"
          "*://*.google.co.ug/*"
          "*://*.google.co.uk/*"
          "*://*.google.com.uy/*"
          "*://*.google.co.uz/*"
          "*://*.google.com.vc/*"
          "*://*.google.co.ve/*"
          "*://*.google.co.vi/*"
          "*://*.google.com.vn/*"
          "*://*.google.vu/*"
          "*://*.google.ws/*"
          "*://*.google.rs/*"
          "*://*.google.co.za/*"
          "*://*.google.co.zm/*"
          "*://*.google.co.zw/*"
          "*://*.google.cat/*"
        ];
        platforms = platforms.all;
      };
    };
    "vim-vixen" = buildMozillaXpiAddon {
      pname = "vim-vixen";
      version = "1.2.3";
      addonId = "vim-vixen@i-beam.org";
      url = "https://addons.mozilla.org/firefox/downloads/file/3845233/vim_vixen-1.2.3.xpi";
      sha256 = "8f86c77ac8e65dfd3f1a32690b56ce9231ac7686d5a86bf85e3d5cc5a3a9e9b5";
      meta = with lib;
      {
        homepage = "https://github.com/ueokande/vim-vixen";
        description = "Accelerates your web browsing with Vim power!!";
        license = licenses.mit;
        mozPermissions = [
          "history"
          "sessions"
          "storage"
          "tabs"
          "clipboardRead"
          "notifications"
          "bookmarks"
          "browserSettings"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "vimium" = buildMozillaXpiAddon {
      pname = "vimium";
      version = "2.4.2";
      addonId = "{d7742d87-e61d-4b78-b8a1-b469842139fa}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4717567/vimium_ff-2.4.2.xpi";
      sha256 = "131e2a67580e7ae9125ab19781159e61409fac47b441fc2782aab76396ead196";
      meta = with lib;
      {
        homepage = "https://github.com/philc/vimium";
        description = "The Hacker's Browser. Vimium provides keyboard shortcuts for navigation and control in the spirit of Vim.";
        license = licenses.mit;
        mozPermissions = [
          "tabs"
          "bookmarks"
          "history"
          "storage"
          "sessions"
          "notifications"
          "scripting"
          "webNavigation"
          "search"
          "clipboardRead"
          "clipboardWrite"
          "<all_urls>"
          "file:///"
          "file:///*/"
        ];
        platforms = platforms.all;
      };
    };
    "vimium-c" = buildMozillaXpiAddon {
      pname = "vimium-c";
      version = "2.13.3";
      addonId = "vimium-c@gdh1995.cn";
      url = "https://addons.mozilla.org/firefox/downloads/file/5259148/vimium_c-2.13.3.xpi";
      sha256 = "f3ef055f60fda19bab7dd93d59c3b29714ee309621d50787a2adbfc2a622aa22";
      meta = with lib;
      {
        homepage = "https://github.com/gdh1995/vimium-c";
        description = "A keyboard shortcut tool for keyboard-based page navigation and browser tab operations with an advanced omnibar and global shortcuts";
        license = licenses.mit;
        mozPermissions = [
          "clipboardRead"
          "clipboardWrite"
          "history"
          "notifications"
          "search"
          "sessions"
          "storage"
          "tabs"
          "webNavigation"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "violentmonkey" = buildMozillaXpiAddon {
      pname = "violentmonkey";
      version = "2.50.0";
      addonId = "{aecec67f-0d10-4fa7-b7c7-609a2db280cf}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5170937/violentmonkey-2.50.0.xpi";
      sha256 = "5e074465c7fdd31934e5b4664e3d2eac54269df575a0c0db52c843fe9afd81df";
      meta = with lib;
      {
        homepage = "https://violentmonkey.github.io/";
        description = "Userscript support for browsers, open source.";
        license = licenses.mit;
        mozPermissions = [
          "tabs"
          "<all_urls>"
          "webRequest"
          "webRequestBlocking"
          "notifications"
          "storage"
          "unlimitedStorage"
          "clipboardWrite"
          "contextMenus"
          "cookies"
        ];
        platforms = platforms.all;
      };
    };
    "visbug" = buildMozillaXpiAddon {
      pname = "visbug";
      version = "0.4.6";
      addonId = "{50864413-c4c8-43b0-80b8-982c4a368ac9}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4310221/visbug-0.4.6.xpi";
      sha256 = "cf337509cdc613b51e124b8db4989a5d1bf55c108d38ec57c3d1af82cc9ce3dc";
      meta = with lib;
      {
        homepage = "https://visbug.web.app";
        description = "Open source browser design tools";
        license = licenses.asl20;
        mozPermissions = [ "activeTab" "contextMenus" "scripting" "storage" ];
        platforms = platforms.all;
      };
    };
    "vue-js-devtools" = buildMozillaXpiAddon {
      pname = "vue-js-devtools";
      version = "7.7.7";
      addonId = "{5caff8cc-3d2e-4110-a88a-003cc85b3858}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4508409/vue_js_devtools-7.7.7.xpi";
      sha256 = "5672cd0d3298fa57f2f51e4644011e4152e6e291f6f338601495dd8037331169";
      meta = with lib;
      {
        homepage = "https://devtools.vuejs.org";
        description = "DevTools extension for debugging Vue.js applications.";
        license = licenses.mit;
        mozPermissions = [ "<all_urls>" "devtools" ];
        platforms = platforms.all;
      };
    };
    "w2g" = buildMozillaXpiAddon {
      pname = "w2g";
      version = "11.3";
      addonId = "{6ea0a676-b3ef-48aa-b23d-24c8876945fb}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5283093/w2g-11.3.xpi";
      sha256 = "45b919b01370e092204b7394a0cce8ba42d2c5d9ce913a4ddd60c319dd3605a2";
      meta = with lib;
      {
        homepage = "https://w2g.tv";
        description = "With Watch2Gether you can watch videos together with your friends. Enhance your Watch2Gether experience with our official browser extension.";
        license = {
          shortName = "w2g.tv";
          fullName = "Watch2Gether Terms of Use";
          url = "https://community.w2g.tv/t/terms-of-use-english/597/1";
          free = false;
        };
        mozPermissions = [
          "activeTab"
          "contextMenus"
          "webNavigation"
          "scripting"
          "storage"
          "https://w2g.tv/*"
          "https://rooms.w2g.tv/*"
          "https://stage.w2g.tv/*"
        ];
        platforms = platforms.all;
      };
    };
    "wakatimes" = buildMozillaXpiAddon {
      pname = "wakatimes";
      version = "4.2.0";
      addonId = "addons@wakatime.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5183280/wakatimes-4.2.0.xpi";
      sha256 = "50df7c3567aa0479b996721916ba0f7c1fad765d755a8b37606fcdbb207629d0";
      meta = with lib;
      {
        homepage = "https://wakatime.com";
        description = "Automatic time tracking for Firefox.";
        license = licenses.mpl20;
        mozPermissions = [
          "alarms"
          "tabs"
          "storage"
          "activeTab"
          "https://api.wakatime.com/*"
          "https://wakatime.com/*"
          "devtools"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "wallabagger" = buildMozillaXpiAddon {
      pname = "wallabagger";
      version = "1.25.3";
      addonId = "{7a7b1d36-d7a4-481b-92c6-9f5427cb9eb1}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5358840/wallabagger-1.25.3.xpi";
      sha256 = "14eb991d0ead418672a40aae0c055967e5d6907e36bce38ccaeec27d1ae6fa55";
      meta = with lib;
      {
        homepage = "https://github.com/wallabag/wallabagger";
        description = "This wallabag v2 extension has the ability to edit title and tags and set starred, archived, or delete states.\nYou can add a page from the icon or through the right click menu on a link or on a blank page spot.";
        license = licenses.mit;
        mozPermissions = [ "storage" "contextMenus" "activeTab" "scripting" ];
        platforms = platforms.all;
      };
    };
    "wappalyzer" = buildMozillaXpiAddon {
      pname = "wappalyzer";
      version = "6.12.16";
      addonId = "wappalyzer@crunchlabz.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5465323/wappalyzer-6.12.16.xpi";
      sha256 = "fdf21b064ed459770025ab0137e1eb96da99086df2566ca9613e5719efbc4e90";
      meta = with lib;
      {
        homepage = "https://www.wappalyzer.com";
        description = "Identify technologies on websites";
        license = {
          shortName = "allrightsreserved";
          fullName = "All Rights Reserved";
          url = "https://en.wikipedia.org/w/index.php?title=All_rights_reserved&oldid=1101263186";
          free = false;
        };
        mozPermissions = [
          "cookies"
          "storage"
          "tabs"
          "webRequest"
          "http://*/*"
          "https://*/*"
        ];
        platforms = platforms.all;
      };
    };
    "watchmarker-for-youtube" = buildMozillaXpiAddon {
      pname = "watchmarker-for-youtube";
      version = "5.1.0";
      addonId = "yourect@coderect.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/4759215/watchmarker_for_youtube-5.1.0.xpi";
      sha256 = "952c188bfcaecc3d8787b00c3fbd9a304db77b9de5bd37e427aec9860c6cfbd4";
      meta = with lib;
      {
        homepage = "http://sniklaus.com/";
        description = "Automatically mark videos on Youtube that you have already watched.";
        license = licenses.gpl3;
        mozPermissions = [
          "alarms"
          "cookies"
          "declarativeNetRequest"
          "declarativeNetRequestWithHostAccess"
          "history"
          "scripting"
          "storage"
          "tabs"
          "webRequest"
          "webRequestBlocking"
          "*://www.youtube.com/*"
          "*://m.youtube.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "wave-accessibility-tool" = buildMozillaXpiAddon {
      pname = "wave-accessibility-tool";
      version = "3.3.4.0";
      addonId = "{9bbf6724-d709-492e-a313-bfed0415a224}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5302563/wave_accessibility_tool-3.3.4.0.xpi";
      sha256 = "9901701cf919fa34228cbce32ef390e806d577f3524ee10ec7e636a1b232a894";
      meta = with lib;
      {
        description = "Evaluate web accessibility within the Firefox browser. When activated, the WAVE extension injects icons and indicators into your page to give feedback about accessibility and to facilitate manual evaluation.";
        license = {
          shortName = "allrightsreserved";
          fullName = "All Rights Reserved";
          url = "https://en.wikipedia.org/w/index.php?title=All_rights_reserved&oldid=1101263186";
          free = false;
        };
        mozPermissions = [
          "activeTab"
          "contextMenus"
          "scripting"
          "webNavigation"
        ];
        platforms = platforms.all;
      };
    };
    "wayback-machine" = buildMozillaXpiAddon {
      pname = "wayback-machine";
      version = "3.2";
      addonId = "wayback_machine@mozilla.org";
      url = "https://addons.mozilla.org/firefox/downloads/file/4047136/wayback_machine_new-3.2.xpi";
      sha256 = "75da413fee7c28e22ed61380f959888ec80c14e2a38f7b6f9d622f8a4ea853e4";
      meta = with lib;
      {
        homepage = "https://archive.org";
        description = "Welcome to the Official Internet Archive Wayback Machine Browser Extension! Go back in time to see how a website has changed through the history of the Web. Save websites, view missing 404 Not Found pages, or read archived books &amp; papers.";
        license = licenses.gpl3;
        mozPermissions = [
          "activeTab"
          "cookies"
          "contextMenus"
          "notifications"
          "storage"
          "webRequest"
          "webRequestBlocking"
          "https://archive.org/*"
          "https://*.archive.org/*"
          "https://hypothes.is/*"
          "<all_urls>"
          "http://*.wikipedia.org/*"
          "https://*.wikipedia.org/*"
        ];
        platforms = platforms.all;
      };
    };
    "web-archives" = buildMozillaXpiAddon {
      pname = "web-archives";
      version = "7.3.3";
      addonId = "{d07ccf11-c0cd-4938-a265-2a4d6ad01189}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4871262/view_page_archive-7.3.3.xpi";
      sha256 = "81ca25bd41392cf4b03d4c1c4c39ebd5a4eaa840ef8a4d26f84b1dd396999a34";
      meta = with lib;
      {
        homepage = "https://github.com/dessant/web-archives#readme";
        description = "View archived and cached versions of web pages on various search engines, such as the Wayback Machine and Archive․is.";
        license = licenses.gpl3Only;
        mozPermissions = [
          "alarms"
          "contextMenus"
          "storage"
          "unlimitedStorage"
          "tabs"
          "activeTab"
          "notifications"
          "webRequest"
          "webRequestBlocking"
          "<all_urls>"
          "scripting"
          "http://*/*"
          "https://*/*"
          "file:///*"
        ];
        platforms = platforms.all;
      };
    };
    "web-clipper-obsidian" = buildMozillaXpiAddon {
      pname = "web-clipper-obsidian";
      version = "1.8.5";
      addonId = "clipper@obsidian.md";
      url = "https://addons.mozilla.org/firefox/downloads/file/5287417/web_clipper_obsidian-1.8.5.xpi";
      sha256 = "fe8a5e2e20cfb22fd2ecac44379f945e1496d21bca5303760423bdcf977067f4";
      meta = with lib;
      {
        homepage = "https://obsidian.md/clipper";
        description = "Save and highlight web pages in a private and durable format that you can access offline. The official browser extension for Obsidian.";
        license = licenses.mit;
        mozPermissions = [
          "activeTab"
          "clipboardWrite"
          "contextMenus"
          "storage"
          "scripting"
          "webRequest"
          "webRequestBlocking"
          "http://*/*"
          "https://*/*"
        ];
        platforms = platforms.all;
      };
    };
    "web-developer" = buildMozillaXpiAddon {
      pname = "web-developer";
      version = "3.0.1";
      addonId = "{c45c406e-ab73-11d8-be73-000a95be3b12}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4306323/web_developer-3.0.1.xpi";
      sha256 = "4d2ce2773186faa385bd95cfff10e244e37a288800497b750bab665d7be21a3d";
      meta = with lib;
      {
        homepage = "http://chrispederick.com/work/web-developer/firefox/";
        description = "The Web Developer extension adds various web developer tools to the browser.";
        license = licenses.lgpl3;
        mozPermissions = [
          "browsingData"
          "cookies"
          "history"
          "scripting"
          "storage"
          "tabs"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "web-eid" = buildMozillaXpiAddon {
      pname = "web-eid";
      version = "2.5.0";
      addonId = "{e68418bc-f2b0-4459-a9ea-3e72b6751b07}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4978521/web_eid_webextension-2.5.0.xpi";
      sha256 = "d6fb209ba0e36bfce7abd8b8e557fdf0385973f015fb5d6806387efe81efbca7";
      meta = with lib;
      {
        description = "Use your electronic identification card for secure authentication and digital signing.";
        license = licenses.mit;
        mozPermissions = [ "*://*/*" "nativeMessaging" "storage" "devtools" ];
        platforms = platforms.all;
      };
    };
    "web-scrobbler" = buildMozillaXpiAddon {
      pname = "web-scrobbler";
      version = "3.25.0";
      addonId = "{799c0914-748b-41df-a25c-22d008f9e83f}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5470597/web_scrobbler-3.25.0.xpi";
      sha256 = "a3a8896fe9380d283bdccd402811add871d28f25971091df16e2230d2af0f016";
      meta = with lib;
      {
        homepage = "https://webscrobbler.com";
        description = "Scrobble music all around the web!";
        license = licenses.mit;
        mozPermissions = [
          "storage"
          "contextMenus"
          "notifications"
          "scripting"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "web-search-navigator" = buildMozillaXpiAddon {
      pname = "web-search-navigator";
      version = "0.5.2";
      addonId = "{ffadac89-63bb-4b04-be90-8cb2aa323171}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4117463/web_search_navigator-0.5.2.xpi";
      sha256 = "838c5e6e1520232716275c1a284fbeaeb3d5ef2ae16a67ee55fdbe208f4e439b";
      meta = with lib;
      {
        homepage = "https://github.com/infokiller/web-search-navigator";
        description = "Boost your searching productivity with Web Search Navigator! Adds keyboard shortcuts to navigate within Google Search results.";
        license = licenses.mit;
        mozPermissions = [
          "storage"
          "*://www.google.com/search*"
          "*://www.google.ad/search*"
          "*://www.google.ae/search*"
          "*://www.google.com.af/search*"
          "*://www.google.com.ag/search*"
          "*://www.google.com.ai/search*"
          "*://www.google.al/search*"
          "*://www.google.am/search*"
          "*://www.google.co.ao/search*"
          "*://www.google.com.ar/search*"
          "*://www.google.as/search*"
          "*://www.google.at/search*"
          "*://www.google.com.au/search*"
          "*://www.google.az/search*"
          "*://www.google.ba/search*"
          "*://www.google.com.bd/search*"
          "*://www.google.be/search*"
          "*://www.google.bf/search*"
          "*://www.google.bg/search*"
          "*://www.google.com.bh/search*"
          "*://www.google.bi/search*"
          "*://www.google.bj/search*"
          "*://www.google.com.bn/search*"
          "*://www.google.com.bo/search*"
          "*://www.google.com.br/search*"
          "*://www.google.bs/search*"
          "*://www.google.bt/search*"
          "*://www.google.co.bw/search*"
          "*://www.google.by/search*"
          "*://www.google.com.bz/search*"
          "*://www.google.ca/search*"
          "*://www.google.cd/search*"
          "*://www.google.cf/search*"
          "*://www.google.cg/search*"
          "*://www.google.ch/search*"
          "*://www.google.ci/search*"
          "*://www.google.co.ck/search*"
          "*://www.google.cl/search*"
          "*://www.google.cm/search*"
          "*://www.google.cn/search*"
          "*://www.google.com.co/search*"
          "*://www.google.co.cr/search*"
          "*://www.google.com.cu/search*"
          "*://www.google.cv/search*"
          "*://www.google.com.cy/search*"
          "*://www.google.cz/search*"
          "*://www.google.de/search*"
          "*://www.google.dj/search*"
          "*://www.google.dk/search*"
          "*://www.google.dm/search*"
          "*://www.google.com.do/search*"
          "*://www.google.dz/search*"
          "*://www.google.com.ec/search*"
          "*://www.google.ee/search*"
          "*://www.google.com.eg/search*"
          "*://www.google.es/search*"
          "*://www.google.com.et/search*"
          "*://www.google.fi/search*"
          "*://www.google.com.fj/search*"
          "*://www.google.fm/search*"
          "*://www.google.fr/search*"
          "*://www.google.ga/search*"
          "*://www.google.ge/search*"
          "*://www.google.gg/search*"
          "*://www.google.com.gh/search*"
          "*://www.google.com.gi/search*"
          "*://www.google.gl/search*"
          "*://www.google.gm/search*"
          "*://www.google.gp/search*"
          "*://www.google.gr/search*"
          "*://www.google.com.gt/search*"
          "*://www.google.gy/search*"
          "*://www.google.com.hk/search*"
          "*://www.google.hn/search*"
          "*://www.google.hr/search*"
          "*://www.google.ht/search*"
          "*://www.google.hu/search*"
          "*://www.google.co.id/search*"
          "*://www.google.ie/search*"
          "*://www.google.co.il/search*"
          "*://www.google.im/search*"
          "*://www.google.co.in/search*"
          "*://www.google.iq/search*"
          "*://www.google.is/search*"
          "*://www.google.it/search*"
          "*://www.google.je/search*"
          "*://www.google.com.jm/search*"
          "*://www.google.jo/search*"
          "*://www.google.co.jp/search*"
          "*://www.google.co.ke/search*"
          "*://www.google.com.kh/search*"
          "*://www.google.ki/search*"
          "*://www.google.kg/search*"
          "*://www.google.co.kr/search*"
          "*://www.google.com.kw/search*"
          "*://www.google.kz/search*"
          "*://www.google.la/search*"
          "*://www.google.com.lb/search*"
          "*://www.google.li/search*"
          "*://www.google.lk/search*"
          "*://www.google.co.ls/search*"
          "*://www.google.lt/search*"
          "*://www.google.lu/search*"
          "*://www.google.lv/search*"
          "*://www.google.com.ly/search*"
          "*://www.google.co.ma/search*"
          "*://www.google.md/search*"
          "*://www.google.me/search*"
          "*://www.google.mg/search*"
          "*://www.google.mk/search*"
          "*://www.google.ml/search*"
          "*://www.google.com.mm/search*"
          "*://www.google.mn/search*"
          "*://www.google.ms/search*"
          "*://www.google.com.mt/search*"
          "*://www.google.mu/search*"
          "*://www.google.mv/search*"
          "*://www.google.mw/search*"
          "*://www.google.com.mx/search*"
          "*://www.google.com.my/search*"
          "*://www.google.co.mz/search*"
          "*://www.google.com.na/search*"
          "*://www.google.com.nf/search*"
          "*://www.google.com.ng/search*"
          "*://www.google.com.ni/search*"
          "*://www.google.ne/search*"
          "*://www.google.nl/search*"
          "*://www.google.no/search*"
          "*://www.google.com.np/search*"
          "*://www.google.nr/search*"
          "*://www.google.nu/search*"
          "*://www.google.co.nz/search*"
          "*://www.google.com.om/search*"
          "*://www.google.com.pa/search*"
          "*://www.google.com.pe/search*"
          "*://www.google.com.pg/search*"
          "*://www.google.com.ph/search*"
          "*://www.google.com.pk/search*"
          "*://www.google.pl/search*"
          "*://www.google.pn/search*"
          "*://www.google.com.pr/search*"
          "*://www.google.ps/search*"
          "*://www.google.pt/search*"
          "*://www.google.com.py/search*"
          "*://www.google.com.qa/search*"
          "*://www.google.ro/search*"
          "*://www.google.ru/search*"
          "*://www.google.rw/search*"
          "*://www.google.com.sa/search*"
          "*://www.google.com.sb/search*"
          "*://www.google.sc/search*"
          "*://www.google.se/search*"
          "*://www.google.com.sg/search*"
          "*://www.google.sh/search*"
          "*://www.google.si/search*"
          "*://www.google.sk/search*"
          "*://www.google.com.sl/search*"
          "*://www.google.sn/search*"
          "*://www.google.so/search*"
          "*://www.google.sm/search*"
          "*://www.google.sr/search*"
          "*://www.google.st/search*"
          "*://www.google.com.sv/search*"
          "*://www.google.td/search*"
          "*://www.google.tg/search*"
          "*://www.google.co.th/search*"
          "*://www.google.com.tj/search*"
          "*://www.google.tk/search*"
          "*://www.google.tl/search*"
          "*://www.google.tm/search*"
          "*://www.google.tn/search*"
          "*://www.google.to/search*"
          "*://www.google.com.tr/search*"
          "*://www.google.tt/search*"
          "*://www.google.com.tw/search*"
          "*://www.google.co.tz/search*"
          "*://www.google.com.ua/search*"
          "*://www.google.co.ug/search*"
          "*://www.google.co.uk/search*"
          "*://www.google.com.uy/search*"
          "*://www.google.co.uz/search*"
          "*://www.google.com.vc/search*"
          "*://www.google.co.ve/search*"
          "*://www.google.vg/search*"
          "*://www.google.co.vi/search*"
          "*://www.google.com.vn/search*"
          "*://www.google.vu/search*"
          "*://www.google.ws/search*"
          "*://www.google.rs/search*"
          "*://www.google.co.za/search*"
          "*://www.google.co.zm/search*"
          "*://www.google.co.zw/search*"
          "*://www.google.cat/search*"
        ];
        platforms = platforms.all;
      };
    };
    "webhint" = buildMozillaXpiAddon {
      pname = "webhint";
      version = "2.4.17";
      addonId = "{e748cb59-4901-4bea-b74a-1d8dab98e3c7}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4344764/webhint-2.4.17.xpi";
      sha256 = "38e3b8244dc05dc3128daf7ed0a35f068afb76e839561eb93bfc3e509bd4752a";
      meta = with lib;
      {
        homepage = "https://webhint.io";
        description = "Check for best practices and common errors with your site's accessibility, speed, security and more.";
        mozPermissions = [ "<all_urls>" "webNavigation" "devtools" ];
        platforms = platforms.all;
      };
    };
    "webxr-api-emulator" = buildMozillaXpiAddon {
      pname = "webxr-api-emulator";
      version = "0.3.3";
      addonId = "{c9bd631a-fdc3-488d-b083-0fed11cefb84}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3717226/webxr_api_emulator-0.3.3.xpi";
      sha256 = "d12b3d35d6a27ddc50a65ebf26ffb83e6fde40546ed277f88e45c1be40da4cca";
      meta = with lib;
      {
        homepage = "https://github.com/MozillaReality/WebXR-emulator-extension";
        description = "Emulate WebXR devices on your browser";
        license = licenses.mpl20;
        mozPermissions = [
          "file://*/*"
          "http://*/*"
          "https://*/*"
          "storage"
          "devtools"
        ];
        platforms = platforms.all;
      };
    };
    "whowrotethat" = buildMozillaXpiAddon {
      pname = "whowrotethat";
      version = "0.23.5.0";
      addonId = "{7c53a467-2542-497a-86fb-59c2904a56d1}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4889269/whowrotethat-0.23.5.0.xpi";
      sha256 = "114d03fb26a2fcf0064dedaefbc2222b3bcbc3907ebd96929d9f31ecf30322a8";
      meta = with lib;
      {
        homepage = "https://www.mediawiki.org/wiki/WWT";
        description = "Explore authorship and revision information visually and directly in Wikipedia articles. Powered by WikiWho.";
        license = licenses.mit;
        mozPermissions = [
          "storage"
          "*://als.wikipedia.org/*"
          "*://af.wikipedia.org/*"
          "*://ar.wikipedia.org/*"
          "*://az.wikipedia.org/*"
          "*://be.wikipedia.org/*"
          "*://bg.wikipedia.org/*"
          "*://bn.wikipedia.org/*"
          "*://bs.wikipedia.org/*"
          "*://ce.wikipedia.org/*"
          "*://cs.wikipedia.org/*"
          "*://cy.wikipedia.org/*"
          "*://da.wikipedia.org/*"
          "*://de.wikipedia.org/*"
          "*://dsb.wikipedia.org/*"
          "*://el.wikipedia.org/*"
          "*://en.wikipedia.org/*"
          "*://eo.wikipedia.org/*"
          "*://es.wikipedia.org/*"
          "*://et.wikipedia.org/*"
          "*://eu.wikipedia.org/*"
          "*://fa.wikipedia.org/*"
          "*://fi.wikipedia.org/*"
          "*://fr.wikipedia.org/*"
          "*://gl.wikipedia.org/*"
          "*://he.wikipedia.org/*"
          "*://hi.wikipedia.org/*"
          "*://hr.wikipedia.org/*"
          "*://hu.wikipedia.org/*"
          "*://ia.wikipedia.org/*"
          "*://id.wikipedia.org/*"
          "*://it.wikipedia.org/*"
          "*://ja.wikipedia.org/*"
          "*://ka.wikipedia.org/*"
          "*://kk.wikipedia.org/*"
          "*://ko.wikipedia.org/*"
          "*://ku.wikipedia.org/*"
          "*://lt.wikipedia.org/*"
          "*://lv.wikipedia.org/*"
          "*://mk.wikipedia.org/*"
          "*://ml.wikipedia.org/*"
          "*://mr.wikipedia.org/*"
          "*://ms.wikipedia.org/*"
          "*://mt.wikipedia.org/*"
          "*://ne.wikipedia.org/*"
          "*://nl.wikipedia.org/*"
          "*://no.wikipedia.org/*"
          "*://pl.wikipedia.org/*"
          "*://pt.wikipedia.org/*"
          "*://ro.wikipedia.org/*"
          "*://ru.wikipedia.org/*"
          "*://sh.wikipedia.org/*"
          "*://simple.wikipedia.org/*"
          "*://sk.wikipedia.org/*"
          "*://sl.wikipedia.org/*"
          "*://sq.wikipedia.org/*"
          "*://sr.wikipedia.org/*"
          "*://sv.wikipedia.org/*"
          "*://sw.wikipedia.org/*"
          "*://ta.wikipedia.org/*"
          "*://te.wikipedia.org/*"
          "*://tg.wikipedia.org/*"
          "*://th.wikipedia.org/*"
          "*://tl.wikipedia.org/*"
          "*://tr.wikipedia.org/*"
          "*://uk.wikipedia.org/*"
          "*://ur.wikipedia.org/*"
          "*://uz.wikipedia.org/*"
          "*://vec.wikipedia.org/*"
          "*://vi.wikipedia.org/*"
          "*://zh.wikipedia.org/*"
        ];
        platforms = platforms.all;
      };
    };
    "widegithub" = buildMozillaXpiAddon {
      pname = "widegithub";
      version = "3.6.2";
      addonId = "{72742915-c83b-4485-9023-b55dc5a1e730}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5308143/widegithub-3.6.2.xpi";
      sha256 = "29233609c778003c9e0c6888f0265dad9267c593f6cdf408832e74e55500a1c8";
      meta = with lib;
      {
        homepage = "https://github.com/fabiocchetti/wide-github/";
        description = "Makes GitHub wide on Mozilla Firefox. Supports GitHub, private Gists, GitHub Enterprise, and custom domains (TLDs).";
        license = licenses.gpl3;
        mozPermissions = [
          "storage"
          "scripting"
          "activeTab"
          "https://github.com/*"
          "https://gist.github.com/*"
          "https://*.github.com/*"
          "https://*.github.io/*"
        ];
        platforms = platforms.all;
      };
    };
    "wikipedia-first" = buildMozillaXpiAddon {
      pname = "wikipedia-first";
      version = "1.0";
      addonId = "wikifirst@mzza.xyz";
      url = "https://addons.mozilla.org/firefox/downloads/file/4232672/wikipedia_first-1.0.xpi";
      sha256 = "90dd279f6a8755a4e1abf5bfb0bee07683f3ef004e59be6f5e53d394017edf8d";
      meta = with lib;
      {
        homepage = "https://github.com/itsjustmustafa/reorder_google_results_extension";
        description = "Reorders Google and DuckDuckGo search results so Wikipedia is on top.";
        license = licenses.gpl2;
        mozPermissions = [
          "*://*.google.com/search*"
          "*://duckduckgo.com/*q=*"
        ];
        platforms = platforms.all;
      };
    };
    "wikipedia-vector-skin" = buildMozillaXpiAddon {
      pname = "wikipedia-vector-skin";
      version = "1.3";
      addonId = "{ebe73c0d-b0fd-4f1c-ac90-64ccc950bb0d}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4061959/wikipedia_vector_skin-1.3.xpi";
      sha256 = "d81defbe5810d3c3b1ae0d7427d7ec2ff148fe846d19864bab41675db49c789b";
      meta = with lib;
      {
        description = "This extension restores the old Wikipedia Layout and Design by appending \"?useskin=vector\" to Wikipedia URLs.";
        license = licenses.mpl20;
        mozPermissions = [
          "storage"
          "webRequest"
          "webRequestBlocking"
          "*://*.mediawiki.org/*"
          "*://*.wikipedia.org/*"
          "*://*.wiktionary.org/*"
          "*://*.wikiquote.org/*"
          "*://*.wikiversity.org/*"
          "*://*.wikivoyage.org/*"
          "*://*.wikimedia.org/*"
          "*://*.wikidata.org/*"
          "*://*.wikinews.org/*"
          "*://*.wikisource.org/*"
          "*://*.wikibooks.org/*"
        ];
        platforms = platforms.all;
      };
    };
    "wikiwand-wikipedia-modernized" = buildMozillaXpiAddon {
      pname = "wikiwand-wikipedia-modernized";
      version = "11.0.0";
      addonId = "jid1-D7momAzRw417Ag@jetpack";
      url = "https://addons.mozilla.org/firefox/downloads/file/4720146/wikiwand_wikipedia_modernized-11.0.0.xpi";
      sha256 = "5201eb24f98f48d6dca5ae328f28b6edba241f9a86ddbffe1bf48c32693af198";
      meta = with lib;
      {
        homepage = "http://www.wikiwand.com";
        description = "Wikipedia, beautifully redesigned. Timelines, top questions, fact-checking, and more. AI built in.";
        license = {
          shortName = "wikiwand";
          fullName = "Terms of Service - Wikiwand";
          url = "https://www.wikiwand.com/terms";
          free = false;
        };
        mozPermissions = [ "declarativeNetRequest" "contextMenus" ];
        platforms = platforms.all;
      };
    };
    "window-titler" = buildMozillaXpiAddon {
      pname = "window-titler";
      version = "3.0";
      addonId = "{35dd5f9a-ca89-4643-b107-f07d09cc94b5}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3365362/window_titler-3.0.xpi";
      sha256 = "9b1be1ce4fdcc25504a6c269f1e686f689bef599b7dcacc9b06b893c8ea11ca6";
      meta = with lib;
      {
        homepage = "https://github.com/tpamula/webextension-window-titler";
        description = "Label your windows and profiles using custom window titles.";
        license = licenses.mit;
        mozPermissions = [ "sessions" "storage" ];
        platforms = platforms.all;
      };
    };
    "windscribe" = buildMozillaXpiAddon {
      pname = "windscribe";
      version = "3.4.14.5";
      addonId = "@windscribeff";
      url = "https://addons.mozilla.org/firefox/downloads/file/5263637/windscribe-3.4.14.5.xpi";
      sha256 = "a1ede7e7f9d0fbac4165cacf593789792f2a891c972be42f7b722d60f3ce8693";
      meta = with lib;
      {
        homepage = "https://windscribe.com";
        description = "Windscribe helps you circumvent censorship, block ads, beacons and trackers on websites you use every day.";
        license = licenses.gpl3;
        mozPermissions = [
          "<all_urls>"
          "proxy"
          "management"
          "tabs"
          "webRequest"
          "webRequestBlocking"
          "activeTab"
          "storage"
          "unlimitedStorage"
          "contextMenus"
          "privacy"
          "webNavigation"
          "notifications"
          "cookies"
          "browserSettings"
          "http://*/*"
          "https://*/*"
          "file://*/*"
          "https://windscribe.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "woordenboek-nederlands" = buildMozillaXpiAddon {
      pname = "woordenboek-nederlands";
      version = "4.20.19";
      addonId = "nl-NL@dictionaries.addons.mozilla.org";
      url = "https://addons.mozilla.org/firefox/downloads/file/3776797/woordenboek_nederlands-4.20.19.xpi";
      sha256 = "ad1cd9588b4864d22310f78675e931db97691ab5fb92a5f52175bf477ebe7afc";
      meta = with lib;
      {
        homepage = "http://www.mozilla-nl.org";
        description = "Dutch dictionary with wordslist from OpenTaal.";
        license = licenses.gpl3;
        mozPermissions = [];
        platforms = platforms.all;
      };
    };
    "xbrowsersync" = buildMozillaXpiAddon {
      pname = "xbrowsersync";
      version = "1.5.2";
      addonId = "{019b606a-6f61-4d01-af2a-cea528f606da}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3546070/xbs-1.5.2.xpi";
      sha256 = "8b58ad5498273e121b1ba5abaf108d2bc9f4fb4795bd5c7e6a3778196f7a0221";
      meta = with lib;
      {
        homepage = "https://www.xbrowsersync.org/";
        description = "Browser syncing as it should be: secure, anonymous and free! Sync bookmarks across your browsers and devices, no sign up required.";
        license = licenses.gpl3;
        mozPermissions = [
          "activeTab"
          "alarms"
          "bookmarks"
          "http://*/"
          "https://*/"
          "notifications"
          "storage"
          "tabs"
          "unlimitedStorage"
        ];
        platforms = platforms.all;
      };
    };
    "xdebug-helper-for-firefox" = buildMozillaXpiAddon {
      pname = "xdebug-helper-for-firefox";
      version = "1.0.10";
      addonId = "{806cbba4-1bd3-4916-9ddc-e719e9ca0cbf}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4141260/xdebug_helper_for_firefox-1.0.10.xpi";
      sha256 = "03190a79c37d7517003349e8aa651a576c28ab4855a5bb004e25785f9b5dea26";
      meta = with lib;
      {
        homepage = "https://github.com/BrianGilbert/xdebug-helper-for-firefox";
        description = "This extension is very useful for PHP developers that are using PHP tools with Xdebug support like PHPStorm, Eclipse with PDT, Netbeans and MacGDBp or any other Xdebug compatible profiling tool like KCacheGrind, WinCacheGrind or Webgrind.";
        license = licenses.mit;
        mozPermissions = [ "tabs" "*://*/*" ];
        platforms = platforms.all;
      };
    };
    "xkit-rewritten" = buildMozillaXpiAddon {
      pname = "xkit-rewritten";
      version = "1.4.2";
      addonId = "{6e710c58-36cc-49d6-b772-bfc3030fa56e}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5385864/xkit_rewritten-1.4.2.xpi";
      sha256 = "cce4c17a991ebb33548fcf1048c39195b0ebff3db23161532d3d2c9d0839dfb6";
      meta = with lib;
      {
        homepage = "https://github.com/AprilSylph/XKit-Rewritten/wiki";
        description = "The enhancement suite for Tumblr's new web interface";
        license = licenses.gpl3;
        mozPermissions = [ "storage" "*://www.tumblr.com/*" ];
        platforms = platforms.all;
      };
    };
    "yang" = buildMozillaXpiAddon {
      pname = "yang";
      version = "2.1.5";
      addonId = "{0a3250b1-58e0-48cb-9383-428f5adc3dc1}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5243799/yang_addon-2.1.5.xpi";
      sha256 = "8d891ba8626819364c1abff8adcfe0bf4cb891434dd3d41b868130dfdf49c86a";
      meta = with lib;
      {
        homepage = "https://github.com/dmlls/yang";
        description = "An open-source, lightweight extension that allows using DuckDuckGo-like bangs anywhere.";
        license = licenses.gpl3;
        mozPermissions = [ "webRequest" "search" "storage" ];
        platforms = platforms.all;
      };
    };
    "yank" = buildMozillaXpiAddon {
      pname = "yank";
      version = "2.1.1";
      addonId = "yank@roosta.sh";
      url = "https://addons.mozilla.org/firefox/downloads/file/4538698/yank-2.1.1.xpi";
      sha256 = "1b0f70cc71fc63a2b5eb112dc6923812220e83febce53a04dc1bea17c69f0035";
      meta = with lib;
      {
        homepage = "https://github.com/roosta/yank#readme";
        description = "Yank URL and title of current tab, format to a chosen markup language, and copy to clipboard";
        license = licenses.mit;
        mozPermissions = [
          "activeTab"
          "clipboardWrite"
          "contextMenus"
          "storage"
        ];
        platforms = platforms.all;
      };
    };
    "ycs-continued" = buildMozillaXpiAddon {
      pname = "ycs-continued";
      version = "1.10.6";
      addonId = "ycs-cont-public@pymaster.tw";
      url = "https://addons.mozilla.org/firefox/downloads/file/5509513/ycs_continued-1.10.6.xpi";
      sha256 = "7d849c6d48b7cb7306afdad2e7ce9ed1c3877bdf0f9d70ba81f15c254d555f2d";
      meta = with lib;
      {
        homepage = "https://github.com/pc035860/YCS-cont";
        description = "Search comments, replies, chat replay, video transcript for the current video on YouTube by contents, authors, time.";
        license = licenses.mit;
        mozPermissions = [ "storage" "scripting" "*://*.youtube.com/*" ];
        platforms = platforms.all;
      };
    };
    "yomitan" = buildMozillaXpiAddon {
      pname = "yomitan";
      version = "26.12.17.0";
      addonId = "{6b733b82-9261-47ee-a595-2dda294a4d08}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5495957/yomitan-26.12.17.0.xpi";
      sha256 = "82cb7ca291e10f10eceb368fafe76f373b8dae97236a670720fc3629fff6a7d0";
      meta = with lib;
      {
        homepage = "https://github.com/themoeway/yomitan";
        description = "Powerful and versatile pop-up dictionary for language learning used by 100,000+ language learners.";
        license = licenses.gpl3;
        mozPermissions = [
          "storage"
          "clipboardWrite"
          "unlimitedStorage"
          "declarativeNetRequest"
          "scripting"
          "contextMenus"
          "http://*/*"
          "https://*/*"
          "file://*/*"
        ];
        platforms = platforms.all;
      };
    };
    "youronlinechoices" = buildMozillaXpiAddon {
      pname = "youronlinechoices";
      version = "0.1.2resigned1";
      addonId = "yoc@edaa.eu";
      url = "https://addons.mozilla.org/firefox/downloads/file/4270703/youronlinechoices_plugin-0.1.2resigned1.xpi";
      sha256 = "b878b3dfd1f3fa2a648f715a089532c936bb4c30ea0eea0f65956d147b9e53ee";
      meta = with lib;
      {
        description = "Helps preserve your choices for online behavioural advertising from companies participating in the European OBA Self-Regulatory Programme.";
        license = licenses.mpl20;
        mozPermissions = [
          "cookies"
          "http://*/*"
          "unlimitedStorage"
          "storage"
        ];
        platforms = platforms.all;
      };
    };
    "youtube-alternative-switch" = buildMozillaXpiAddon {
      pname = "youtube-alternative-switch";
      version = "2.1.1";
      addonId = "{0290a66b-cebd-47e3-9475-9da502aab1ff}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4256674/youtube_alternative_switch-2.1.1.xpi";
      sha256 = "b084a37c2f9fa125ed088a88796af3101462399f03968df0678c72fbdf803498";
      meta = with lib;
      {
        homepage = "https://codeberg.org/willswats/youtube-alternative-switch";
        description = "Quickly switch videos between YouTube, Piped, Invidious and Chat Replay.";
        license = licenses.mit;
        mozPermissions = [ "tabs" "contextMenus" "storage" ];
        platforms = platforms.all;
      };
    };
    "youtube-auto-hd-fps" = buildMozillaXpiAddon {
      pname = "youtube-auto-hd-fps";
      version = "1.22.0";
      addonId = "avi6106@gmail.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5508415/youtube_auto_hd_fps-1.22.0.xpi";
      sha256 = "3f0fe064fcb161b40051eff611943ca79c5991246c796302f68a0e7fb500a52f";
      meta = with lib;
      {
        homepage = "https://avi12.com/youtube-auto-hd";
        description = "Automatically set the videos' quality on YouTube according to their FPS!";
        license = licenses.gpl3;
        mozPermissions = [
          "cookies"
          "storage"
          "https://www.youtube-nocookie.com/*"
          "https://www.youtube.com/*"
          "https://youtube.googleapis.com/*"
          "https://m.youtube.com/*"
          "https://music.youtube.com/*"
          "https://*.youtube.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "youtube-cards" = buildMozillaXpiAddon {
      pname = "youtube-cards";
      version = "1.0.4";
      addonId = "{fef652df-dd80-450e-b64a-567abeb3aa4b}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4050818/youtube_cards-1.0.4.xpi";
      sha256 = "e6e983fe3495d9106a6d27efc56acaeff91474af407be3c45236da0df7f142d7";
      meta = with lib;
      {
        homepage = "https://unhook.app";
        description = "Remove YouTube end cards and end screen recommendation videowall.";
        license = {
          shortName = "allrightsreserved";
          fullName = "All Rights Reserved";
          url = "https://en.wikipedia.org/w/index.php?title=All_rights_reserved&oldid=1101263186";
          free = false;
        };
        mozPermissions = [
          "storage"
          "https://*.youtube.com/*"
          "https://*.youtube-nocookie.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "youtube-enhancer-vc" = buildMozillaXpiAddon {
      pname = "youtube-enhancer-vc";
      version = "1.38.0";
      addonId = "{c49b13b1-5dee-4345-925e-0c793377e3fa}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5483110/youtube_enhancer_vc-1.38.0.xpi";
      sha256 = "15d9574d29aa585071b731003fcf50c92e2929f27b2cb4ab69e6a88e62fc8392";
      meta = with lib;
      {
        homepage = "https://github.com/YouTube-Enhancer/extension";
        description = "🚀 Enhance your YouTube experience with this powerful browser extension. Features include customizable volume control, automatic quality settings, playback speed adjustments, volume boost, and more. Build from scratch with easy steps.";
        license = licenses.mit;
        mozPermissions = [
          "activeTab"
          "storage"
          "tabs"
          "scripting"
          "https://m.youtube.com/*"
          "https://www.youtube.com/*"
          "https://youtube.com/*"
          "https://yt-enhancer.dev/css-snippets*"
        ];
        platforms = platforms.all;
      };
    };
    "youtube-high-definition" = buildMozillaXpiAddon {
      pname = "youtube-high-definition";
      version = "118.0.9";
      addonId = "{7b1bf0b6-a1b9-42b0-b75d-252036438bdc}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4344731/youtube_high_definition-118.0.9.xpi";
      sha256 = "99195aac88a26aa194ace2f0075d9b4e7710ac3f0c700d18ad3db57b656ee517";
      meta = with lib;
      {
        homepage = "http://barisderin.com/";
        description = "YouTube High Definition is a powerful tool that automatically plays all YouTube videos in HD, changes video player size, offers auto-stop and mute, and much more.";
        license = licenses.lgpl3;
        mozPermissions = [
          "storage"
          "*://*.youtube.com/*"
          "*://*.youtube-nocookie.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "youtube-no-translation" = buildMozillaXpiAddon {
      pname = "youtube-no-translation";
      version = "2.26.3";
      addonId = "{9a3104a2-02c2-464c-b069-82344e5ed4ec}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5448779/youtube_no_translation-2.26.3.xpi";
      sha256 = "09be832449680746c2f51de1975ee1f5ce8f0853211ab9fadef2c7c5cb41d740";
      meta = with lib;
      {
        description = "Keeps YouTube content in its original language (Titles, Audio Tracks, Descriptions...)";
        mozPermissions = [
          "storage"
          "*://*.youtube.com/*"
          "*://*.youtube-nocookie.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "youtube-nonstop" = buildMozillaXpiAddon {
      pname = "youtube-nonstop";
      version = "0.9.2";
      addonId = "{0d7cafdd-501c-49ca-8ebb-e3341caaa55e}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4187690/youtube_nonstop-0.9.2.xpi";
      sha256 = "7659d180f76ea908ea81b84ed9bdd188624eaaa62b88accbe6d8ad4e8caeff38";
      meta = with lib;
      {
        homepage = "https://github.com/lawfx/YoutubeNonStop";
        description = "Tired of getting that \"Video paused. Continue watching?\" confirmation dialog?\nThis extension autoclicks it, so you can listen to your favorite music uninterrupted.\n\nWorking on YouTube and YouTube Music!";
        license = licenses.mit;
        mozPermissions = [
          "https://www.youtube.com/*"
          "https://music.youtube.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "youtube-recommended-videos" = buildMozillaXpiAddon {
      pname = "youtube-recommended-videos";
      version = "1.6.9";
      addonId = "myallychou@gmail.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/4733035/youtube_recommended_videos-1.6.9.xpi";
      sha256 = "46bbf40b781ace323771ff193c5de2785b410d5d883641f8f07c393a8f96d69c";
      meta = with lib;
      {
        homepage = "https://unhook.app";
        description = "Hide YouTube related videos, comments, video suggestions wall, homepage recommendations, trending tab, and other distractions.";
        license = {
          shortName = "unhook-eula";
          fullName = "End-User License Agreement for Unhook: Remove YouTube Recommended Videos Comments";
          url = "https://addons.mozilla.org/en-US/firefox/addon/youtube-recommended-videos/eula/},";
          free = false;
        };
        mozPermissions = [
          "storage"
          "webRequest"
          "https://www.youtube.com/*"
          "https://m.youtube.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "youtube-redux" = buildMozillaXpiAddon {
      pname = "youtube-redux";
      version = "3.12.0";
      addonId = "{2d4c0962-e9ff-4cad-8039-9a8b80d9b8b6}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4789820/youtube_redux-3.12.0.xpi";
      sha256 = "fa020fa40285f23e0a5ec46d09a6b6a699e151b8c5ddda8cca6a8eb28ebfa20b";
      meta = with lib;
      {
        description = "Replicate old YouTube look and features within the modern layout!";
        license = licenses.mit;
        mozPermissions = [ "activeTab" "storage" "*://*.youtube.com/*" ];
        platforms = platforms.all;
      };
    };
    "youtube-screenshot-button" = buildMozillaXpiAddon {
      pname = "youtube-screenshot-button";
      version = "4.4.2";
      addonId = "{d8b32864-153d-47fb-93ea-c273c4d1ef17}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4664688/youtube_screenshot_button-4.4.2.xpi";
      sha256 = "b09eaedad09af35403e9f708aeac7f7056785caf5d176ceefb9de30613783e2c";
      meta = with lib;
      {
        homepage = "https://github.com/gurumukhi/youtube-screenshot";
        description = "Take screenshots from YouTube Videos &amp; YouTube Shorts. The addon adds screenshot button &amp; also enables Shift+A shortcut.";
        license = licenses.mpl20;
        mozPermissions = [
          "storage"
          "clipboardWrite"
          "notifications"
          "*://*.youtube.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "youtube-shorts-block" = buildMozillaXpiAddon {
      pname = "youtube-shorts-block";
      version = "1.5.3";
      addonId = "{34daeb50-c2d2-4f14-886a-7160b24d66a4}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4487339/youtube_shorts_block-1.5.3.xpi";
      sha256 = "774896393bc782db2d79992a337d782963766365723c4bbab73d53a63feb2043";
      meta = with lib;
      {
        description = "Play the Youtube shorts video as if it were a normal video.\nand hide \"shorts\"tab and videos (optional).";
        license = licenses.mit;
        mozPermissions = [
          "storage"
          "*://*.youtube.com/*"
          "*://m.youtube.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "youtube-subscription-groups" = buildMozillaXpiAddon {
      pname = "youtube-subscription-groups";
      version = "18.12.41";
      addonId = "danabok16@gmail.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5502462/youtube_subscription_groups-18.12.41.xpi";
      sha256 = "2a4f9680149b6ffbd560cacfe7d4896781fe43e9d84bb75d0e94bdc8ecb0fa8e";
      meta = with lib;
      {
        homepage = "https://pockettube.io";
        description = "The best way to group your subscriptions\nUsing this simple extension you can create collections that seamlessly fit into YouTube's layout.";
        mozPermissions = [
          "alarms"
          "storage"
          "unlimitedStorage"
          "identity"
          "contextMenus"
          "https://*.youtube.com/*"
          "webRequest"
        ];
        platforms = platforms.all;
      };
    };
    "youtube-suite-search-fixer" = buildMozillaXpiAddon {
      pname = "youtube-suite-search-fixer";
      version = "10.2";
      addonId = "MinYT@example.org";
      url = "https://addons.mozilla.org/firefox/downloads/file/5484588/youtube_suite_search_fixer-10.2.xpi";
      sha256 = "fa5ac433ae16c0140d362ad357e35838ba090f708a142e1c66b9428178eb0ba2";
      meta = with lib;
      {
        homepage = "https://phoennix.gitlab.io/youtubesearchfix/";
        description = "Remove ALL distracting search results, redirect shorts back to legacy page and try little visual changes suited for low resolution screens.";
        license = licenses.cc-by-sa-40;
        mozPermissions = [
          "storage"
          "https://www.youtube.com/*"
          "https://m.youtube.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "ytcfilter" = buildMozillaXpiAddon {
      pname = "ytcfilter";
      version = "4.0.3";
      addonId = "{20f2dcdf-6f8d-4aeb-862b-b13174475d9c}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5297575/ytcfilter-4.0.3.xpi";
      sha256 = "a4044dadc0e2682f491ed687fd934e33dc5314e51219954bf58278ec03e695e6";
      meta = with lib;
      {
        description = "The most powerful and intuitive YouTube chat filter extension.";
        license = licenses.mit;
        mozPermissions = [
          "storage"
          "unlimitedStorage"
          "https://www.youtube.com/live_chat*"
          "https://www.youtube.com/live_chat_replay*"
          "https://studio.youtube.com/live_chat*"
          "https://studio.youtube.com/live_chat_replay*"
          "https://www.youtube.com/embed/ytcfilter_embed?*"
        ];
        platforms = platforms.all;
      };
    };
    "yubal" = buildMozillaXpiAddon {
      pname = "yubal";
      version = "0.1.0";
      addonId = "yubal@guillevc.xyz";
      url = "https://addons.mozilla.org/firefox/downloads/file/4713932/yubal-0.1.0.xpi";
      sha256 = "952c8123b11fe54fac3e56fd778e59039ba5a773305fb5658cb3aa20b5514724";
      meta = with lib;
      {
        homepage = "https://yubal.guillevc.dev";
        description = "Browser companion for yubal, a self-hosted YouTube Music library manager. Queue downloads and subscribe to playlists directly from YouTube pages.";
        license = licenses.mit;
        mozPermissions = [ "storage" "activeTab" "tabs" ];
        platforms = platforms.all;
      };
    };
    "zen-internet" = buildMozillaXpiAddon {
      pname = "zen-internet";
      version = "4.0.0";
      addonId = "{91aa3897-2634-4a8a-9092-279db23a7689}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5403386/zen_internet-4.0.0.xpi";
      sha256 = "728d65c638c6a0c5d1b8b31fb68e38204b41839610c41328cdebc21435b42f6a";
      meta = with lib;
      {
        homepage = "https://www.sameerasw.com";
        description = "Inject custom css to make the web beautiful in Zen Browser";
        license = licenses.mit;
        mozPermissions = [
          "activeTab"
          "storage"
          "tabs"
          "webNavigation"
          "alarms"
          "unlimitedStorage"
          "<all_urls>"
        ];
        platforms = platforms.all;
      };
    };
    "zeroomega" = buildMozillaXpiAddon {
      pname = "zeroomega";
      version = "3.6.0";
      addonId = "suziwen1@gmail.com";
      url = "https://addons.mozilla.org/firefox/downloads/file/5471406/zeroomega-3.6.0.xpi";
      sha256 = "52bce73323ba6c47b51ca491c3853cac887ac06dd0f04abb36e8a5e2b197f240";
      meta = with lib;
      {
        description = "Manage and switch between multiple proxies quickly &amp; easily.";
        license = licenses.gpl3;
        mozPermissions = [
          "proxy"
          "tabs"
          "alarms"
          "storage"
          "unlimitedStorage"
          "webRequest"
          "webRequestBlocking"
          "contextMenus"
        ];
        platforms = platforms.all;
      };
    };
    "zhihu-blocker" = buildMozillaXpiAddon {
      pname = "zhihu-blocker";
      version = "2.0.0";
      addonId = "zhihu-blocker@dzming.li";
      url = "https://addons.mozilla.org/firefox/downloads/file/4929381/2977607-2.0.0.xpi";
      sha256 = "e0e1b27847c8281488a4c437db16eebd8e45e851b228a6b1fb7d0ce9e1a0d26b";
      meta = with lib;
      {
        description = "本插件能屏蔽知乎首页的所有推荐内容和热搜栏，但保留关注和搜索功能，有助于数字健康。";
        license = licenses.agpl3Only;
        mozPermissions = [ "*://www.zhihu.com/*" ];
        platforms = platforms.all;
      };
    };
    "zhihu-undirect" = buildMozillaXpiAddon {
      pname = "zhihu-undirect";
      version = "1.1.2resigned1";
      addonId = "{e1896037-b13b-4fe4-9aaf-3fc14d0f5c54}";
      url = "https://addons.mozilla.org/firefox/downloads/file/4272066/zhihu_undirect-1.1.2resigned1.xpi";
      sha256 = "d1d756aa992b3ec2af66e7fc72eb37ced230669fe9c3f54d4574db9813478b65";
      meta = with lib;
      {
        homepage = "https://github.com/paicha/zhihu-undirect";
        description = "移除知乎外部链接重定向，加速上网、避免访问追踪。";
        license = licenses.mit;
        mozPermissions = [ "*://*.zhihu.com/*" ];
        platforms = platforms.all;
      };
    };
    "zhongwen" = buildMozillaXpiAddon {
      pname = "zhongwen";
      version = "5.17.0";
      addonId = "{dedb3663-6f13-4c6c-bf0f-5bd111cb2c79}";
      url = "https://addons.mozilla.org/firefox/downloads/file/5062588/zhongwen-5.17.0.xpi";
      sha256 = "6a508b43069c450c1eceb1354dc4ec3a956927794e553d29a98234f451c3360c";
      meta = with lib;
      {
        homepage = "https://github.com/cschiller/zhongwen";
        description = "Official Firefox port of the Zhongwen Chrome extension (http://github.com/cschiller/zhongwen). Translate Chinese characters by hovering over them with the mouse. Includes internal word list, links to Chinese Grammar Wiki, tone colors, and more.";
        license = licenses.gpl2;
        mozPermissions = [ "contextMenus" "tabs" "<all_urls>" ];
        platforms = platforms.all;
      };
    };
    "zoom-image" = buildMozillaXpiAddon {
      pname = "zoom-image";
      version = "2.7.1";
      addonId = "{b14f4076-e80d-4baa-8c7d-8c65dfd2519c}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3717935/zoom_image-2.7.1.xpi";
      sha256 = "a4dd818b5a8a99b945de31797715c7d8d7350fcdfb2450ea6aff200d631c8941";
      meta = with lib;
      {
        homepage = "http://crossblade.her.jp/addon/ff_zoomimage/index.php";
        description = "As though the mouse wheel rotate by the right click on the images, you can do the images extenting / reducing / rotating and so on.\nIt can be expanded regardless of design. Also you can drag zoomed images.";
        license = licenses.mpl20;
        mozPermissions = [
          "contextMenus"
          "activeTab"
          "storage"
          "http://*/*"
          "https://*/*"
          "file://*/*"
        ];
        platforms = platforms.all;
      };
    };
    "zoom-page-we" = buildMozillaXpiAddon {
      pname = "zoom-page-we";
      version = "19.13";
      addonId = "zoompage-we@DW-dev";
      url = "https://addons.mozilla.org/firefox/downloads/file/4098225/zoom_page_we-19.13.xpi";
      sha256 = "00ef2331283fdfe337fa26d65fee16b1c0409b240401aabf8cae6f56ef08d601";
      meta = with lib;
      {
        description = "Zoom web pages (either per-site or per-tab) using full-page zoom, text-only zoom and minimum font size. Fit-to-width zooming can be applied to pages automatically. Fit-to-window scaling  can be applied to small images.";
        license = licenses.gpl2;
        mozPermissions = [
          "tabs"
          "webNavigation"
          "contextMenus"
          "notifications"
          "storage"
          "browserSettings"
          "http://*/*"
          "https://*/*"
          "file:///*"
        ];
        platforms = platforms.all;
      };
    };
    "zoom-redirector" = buildMozillaXpiAddon {
      pname = "zoom-redirector";
      version = "1.0.2";
      addonId = "{2d0a18e8-6b0a-4c8c-9256-6e00c01f07fe}";
      url = "https://addons.mozilla.org/firefox/downloads/file/3620533/zoom_redirector-1.0.2.xpi";
      sha256 = "fa505a34cabd8ba22625892cfb48103a4c06118b8f95d9fe2e49e57ef350a3a7";
      meta = with lib;
      {
        homepage = "https://github.com/arkadiyt/zoom-redirector";
        description = "Zoom Redirector transparently redirects any meeting links to use Zoom's browser based web client.";
        license = licenses.mit;
        mozPermissions = [
          "webRequest"
          "webRequestBlocking"
          "*://*.zoom.us/*"
          "*://*.zoomgov.com/*"
        ];
        platforms = platforms.all;
      };
    };
    "zybooks-auto" = buildMozillaXpiAddon {
      pname = "zybooks-auto";
      version = "1.0";
      addonId = "zybooksautofirefox@dalmiz";
      url = "https://addons.mozilla.org/firefox/downloads/file/4439822/zybooks_auto-1.0.xpi";
      sha256 = "bb39a650cd3e14e7f9736d80fbc160093514452296e0f182a2499c42f81502b5";
      meta = with lib;
      {
        description = "A firefox port of Zybooks Auto from the chrome web store.\nAutomatically speeds through ZyBooks participation assignments, so you don't have to click through each module individually.";
        license = licenses.mit;
        mozPermissions = [ "https://learn.zybooks.com/*" ];
        platforms = platforms.all;
      };
    };
  }