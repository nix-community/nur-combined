{stdenv, lib, fetchFromGitHub, xcbuildHook, unstableGitUpdater, maintainers}: stdenv.mkDerivation {
    pname = "impluse";
    version = "0-unstable-2026-11-30";
    src = fetchFromGitHub {
        owner = "boredzo";
        repo = "impluse-hfs";
        rev = "4b5a287fcf8f0a90ab176e1f34dd74c187f5d230";
        hash = "sha256-QbDCsey53nK+uKRBhXZocC8SbvZ+FEB4QUecxoXWXTs=";
    };
    nativeBuildInputs = [xcbuildHook];
    xcbuildFlags = ["CLANG_ENABLE_MODULES=NO"];
    env.NIX_LDFLAGS = "-framework CoreServices";
    # Remove spurious `__block` from instance variables to fix Clang 23 build
    postPatch = ''
        substituteInPlace common/ImpCatalogBuilder.m \
            --replace-fail '__block HFSCatalogNodeID _largestCNIDYet;' 'HFSCatalogNodeID _largestCNIDYet;' \
            --replace-fail '__block HFSCatalogNodeID _firstUnusedCNID;' 'HFSCatalogNodeID _firstUnusedCNID;'
    '';
    installPhase = ''
        runHook preInstall
        mkdir -p "$out"/bin
        cp Products/Release/impluse-hfs "$out"/bin/impluse
        runHook postInstall
    '';
    meta = {
        description = "Tool for converting HFS (Mac OS Standard) volumes to HFS+ (Mac OS Extended) format";
        homepage = "https://github.com/boredzo/impluse-hfs";
        platforms = lib.platforms.darwin;
        license = lib.licenses.bsd3;
        mainProgram = "impluse";
        maintainers = [maintainers.Rhys-T];
    };
    passthru.updateScript = unstableGitUpdater {
        # Currently gets `fatal: shallow file has changed since we read it` without this:
        hardcodeZeroVersion = true;
    };
}
