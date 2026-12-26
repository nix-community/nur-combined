{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
  makeBinaryWrapper,
  nodejs,
}:
# Upstream commits no lockfile: its release CI runs a bare `npm install` for the
# dev dependencies and then `node build/build.mjs` (esbuild bundles every src/
# import, so the whole devDependency tree is needed at build time). `package-lock.json`
# here is generated once from the tag with `npm install --package-lock-only`
# and must be regenerated when `version` moves, so `npm ci` stays reproducible.
buildNpmPackage rec {
  pname = "context-mode";
  version = "2.2.25";

  src = fetchFromGitHub {
    owner = "mksglu";
    repo = "context-mode";
    rev = "v${version}";
    hash = "sha256-OFRClGbz+1LfRefupUJdwvHpQCEuKbBKBjM/8X4b/SQ=";
  };

  postPatch = ''
    cp ${./package-lock.json} package-lock.json
  '';

  npmDepsHash = "sha256-9l0DhrC8Rsi31/4FW7AL4CwcATpcWW7kUNlu46djZd4=";

  nativeBuildInputs = [ makeBinaryWrapper ];

  dontNpmBuild = true;
  buildPhase = ''
    runHook preBuild
    node build/build.mjs --out release-out --version ${version}
    runHook postBuild
  '';

  # Bundles are self-contained (no runtime node_modules): install the release
  # layout under lib/node_modules so createRequire(import.meta.url) resolves
  # relative to the CLI, and wrap cli.mjs for the interpreter.
  installPhase = ''
    runHook preInstall

    mkdir -p $out/lib/node_modules/${pname}
    cp -r release-out/. $out/lib/node_modules/${pname}/

    makeBinaryWrapper ${lib.getExe nodejs} $out/bin/${pname} \
      --add-flags "$out/lib/node_modules/${pname}/cli.mjs"

    runHook postInstall
  '';

  meta = with lib; {
    description = "A free, local plugin for 11 coding agents. It keeps tool output out of your agent's context window and keeps all usage data on your machine.";
    homepage = "https://github.com/mksglu/context-mode";
    license = licenses.elastic20;
    platforms = platforms.linux;
    sourceProvenance = with sourceTypes; [ fromSource ];
    mainProgram = pname;
  };
}
