{
  fetchFromGitHub,
  lib,
  mkNginxPlugin,
  unstableGitUpdater,
}:

mkNginxPlugin (finalAttrs: {
  pname = "ja4-nginx-module";
  version = "0-unstable-2026-12-25";
  __structuredAttrs = true;
  strictDeps = true;

  src = fetchFromGitHub {
    owner = "FoxIO-LLC";
    repo = "ja4-nginx-module";
    rev = "973a526227a3003a7875ccada54519f797cc48f8";
    hash = "sha256-WNLahAlJ7p2sLPOXvJF6PZqiqzdBTUiM6T7I6JvmFsQ=";
  };

  passthru.updateScript = unstableGitUpdater {
    url = "https://github.com/FoxIO-LLC/ja4-nginx-module";
    hardcodeZeroVersion = true;
  };

  meta = {
    description = "JA4+ TLS fingerprint module for nginx";
    homepage = "https://github.com/FoxIO-LLC/ja4-nginx-module";
    license = lib.licenses.unfree;
    maintainers = with lib.maintainers; [ xddxdd ];
  };
})
