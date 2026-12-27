{
  fetchFromGitHub,
  lib,
  mkNginxPlugin,
  unstableGitUpdater,
  zstd,
}:

mkNginxPlugin (finalAttrs: {
  pname = "zstd-nginx-module";
  version = "0-unstable-2026-12-27";
  __structuredAttrs = true;
  strictDeps = true;

  src = fetchFromGitHub {
    owner = "HanadaLee";
    repo = "ngx_http_zstd_module";
    rev = "0d628a42e9af717afc81d75f600ff5b4836a5cb6";
    hash = "sha256-WkSBSGa52OFICGggZ9TwJ+EWnjIeSra+kxs8bwgiIiU=";
  };

  buildInputs = [ zstd ];

  passthru.updateScript = unstableGitUpdater {
    url = "https://github.com/HanadaLee/ngx_http_zstd_module";
    hardcodeZeroVersion = true;
  };

  meta = {
    description = "HTTP zstd compression module for nginx";
    homepage = "https://github.com/HanadaLee/ngx_http_zstd_module";
    license = lib.licenses.bsd2;
    maintainers = with lib.maintainers; [ xddxdd ];
  };
})
