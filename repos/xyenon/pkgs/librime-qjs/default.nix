{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  librime,
  unstableGitUpdater,
}:

stdenvNoCC.mkDerivation {
  __structuredAttrs = true;

  pname = "librime-qjs";
  version = "1.3.0-unstable-2026-12-23";
  src = fetchFromGitHub {
    owner = "HuangJian";
    repo = "librime-qjs";
    rev = "acd6ebada938b3f36e1270e494b97837662d914c";
    fetchSubmodules = true;
    hash = "sha256-kr5ZkIrs4U+qurF6d1BTo51TuIZxpZ+Op/l9phynnUg=";
  };

  postPatch = ''
    # Count an empty argument list as zero even in strict C++ mode.
    substituteInPlace src/engines/for_each_macros.h \
      --replace-fail '_, ##__VA_ARGS__' '_ __VA_OPT__(,) __VA_ARGS__'
  '';

  installPhase = ''
    runHook preInstall

    mkdir $out
    cp --archive --verbose src/ tests/ thirdparty/ $out
    install --mode=644 --verbose --target-directory=$out CMakeLists.txt LICENSE readme.md

    runHook postInstall
  '';

  passthru.updateScript = unstableGitUpdater {
    tagPrefix = "v";
    tagFormat = "v*";
  };

  meta = {
    description = "Bring a fresh JavaScript plugin ecosystem to the Rime Input Method Engine";
    homepage = "https://github.com/HuangJian/librime-qjs";
    license = lib.licenses.bsd3;
    maintainers = with lib.maintainers; [ xyenon ];
    # librime-qjs uses the logging facade introduced in librime 1.18.0.
    broken = lib.versionOlder librime.version "1.18.0";
  };
}
