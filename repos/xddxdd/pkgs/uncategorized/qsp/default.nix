{
  fetchFromGitHub,
  stdenv,
  lib,
  cmake,
  pkg-config,
  qsp-lib,
  wxwidgets_3_2,
}:
let
  qspSrc = fetchFromGitHub {
    owner = "QSPFoundation";
    repo = "qspgui";
    rev = "0cd6a8fe049fbf82321378148519b503353099a0";
    hash = "sha256-ClrgKMBHffYXbO2HPlcl9o/9nv/VKaxUjeNvD8yJSSE=";
  };

  qsp-wx = wxwidgets_3_2.overrideAttrs (old: {
    pname = "qsp-wx";
    version = "003b09ccf8b0fd4243de10b3a3ee3472a7435cdf";
    src = fetchFromGitHub {
      owner = "wxWidgets";
      repo = "wxWidgets";
      rev = "003b09ccf8b0fd4243de10b3a3ee3472a7435cdf";
      fetchSubmodules = true;
      hash = "sha256-DnbfehLgbx5g9keLkvXU6MPuAw8qDuXOoW7FbuvdBtI=";
    };
    patches = (old.patches or [ ]) ++ [
      (qspSrc + "/build_wx/wxPatch.diff")
    ];

    configureFlags = builtins.filter (
      v:
      !builtins.elem v [
        "--enable-compat28"
        "--disable-compat28"
        "--enable-unicode"
      ]
    ) old.configureFlags;
  });
in
stdenv.mkDerivation (finalAttrs: {
  pname = "qsp";
  version = "5.9.6-b1-unstable-2026-12-10";
  src = fetchFromGitHub {
    owner = "QSPFoundation";
    repo = "qspgui";
    rev = "0cd6a8fe049fbf82321378148519b503353099a0";
    hash = "sha256-ClrgKMBHffYXbO2HPlcl9o/9nv/VKaxUjeNvD8yJSSE=";
  };
  __structuredAttrs = true;
  strictDeps = true;
  patches = [ ./use-prebuilt-qsp-lib.patch ];

  nativeBuildInputs = [
    cmake
    pkg-config
    qsp-wx
  ];
  buildInputs = [
    qsp-lib
    qsp-wx
  ];

  cmakeFlags = [ (lib.cmakeBool "USE_INSTALLED_WX" true) ];

  passthru = {
    inherit qsp-lib qsp-wx;
  };

  passthru.updateScript = [ (toString ./update.sh) ];
  meta = {
    maintainers = with lib.maintainers; [ xddxdd ];
    description = "Interactive Fiction development platform (GUI application)";
    homepage = "https://github.com/QSPFoundation/qspgui";
    license = lib.licenses.gpl2Only;
    mainProgram = "qspgui";
  };
})
