{
  lib,
  fetchFromGitLab,
  buildPythonPackage,
  setuptools,
  dbus,
}:

buildPythonPackage {
  pname = "dbussy";
  version = "1.3-unstable-2026-10-29";
  pyproject = true;

  src = fetchFromGitLab {
    owner = "ldo";
    repo = "dbussy";
    rev = "6bd52a849e631e0432a7d7bc7b07651bdbff9f0e";
    hash = "sha256-VAFiGO7B10FIwzd6c4ZPQXCn/qONEn+ZAEnr4IDuExI=";
  };

  build-system = [ setuptools ];

  pythonImportsCheck = [ "dbussy" ];

  prePatch = ''
    substituteInPlace dbussy.py \
      --replace-fail libdbus-1.so.3 ${dbus.lib}/lib/libdbus-1.so.3
  '';

  meta = {
    description = "Python binding for D-Bus using asyncio";
    homepage = "https://gitlab.com/ldo/dbussy";
    license = lib.licenses.lgpl21;
    platforms = lib.platforms.linux;
    maintainers = with lib.maintainers; [ nagy ];
  };
}
