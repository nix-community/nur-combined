{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  nix-update-script,
  versionCheckHook,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "clx";
  version = "0.6.0";

  strictDeps = true;
  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "samyeyo";
    repo = "clx";
    tag = "v${finalAttrs.version}";
    hash = "sha256-gAMdu3aAQkFoNOmxdUO4SU5ieaD7quwxbWuzmj9yiuE=";
  };

  nativeBuildInputs = [ cmake ];

  postPatch = ''
        substituteInPlace src/runtime/os.cpp \
          --replace-fail '#include <filesystem>' '#include <climits>
    #include <filesystem>'
        # Nix's binutils ar/strip lose GCC's LTO archive index.
        substituteInPlace CMakeLists.txt \
          --replace-fail 'set(CLX_LTO_FLAG -flto=auto)' 'set(CLX_LTO_FLAG "")'
  '';

  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = true;

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Ahead-of-time Lua compiler using C++20 backend";
    homepage = "https://github.com/samyeyo/clx";
    changelog = "https://github.com/samyeyo/clx/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ nagy ];
    mainProgram = "clx";
    platforms = lib.platforms.all;
  };
})
