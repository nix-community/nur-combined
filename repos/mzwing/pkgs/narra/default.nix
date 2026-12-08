{
  lib,
  stdenv,
  source,
}: let
  cc = "${stdenv.cc}/bin/${stdenv.cc.targetPrefix}cc";
in
  stdenv.mkDerivation {
    pname = "narra";
    inherit (source) src version;

    postPatch = ''
      substituteInPlace selfhost/src/driver/version.nra \
        --replace-fail 'export const VERSION = "dev"' 'export const VERSION = "${source.version}"'
    '';

    # narrac reads CC as a single executable without flags; keep the installed binary unwrapped so project CCs still work
    buildPhase = ''
      runHook preBuild

      export HOME=$(mktemp -d)
      export CC=${cc}
      sh selfhost/bootstrap.sh bootstrap
      ./bootstrap/narrac build -release -o narrac selfhost

      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall

      install -Dm755 narrac $out/bin/narrac
      install -Dm644 editors/textmate/narra.tmLanguage.json -t $out/share/narra
      install -Dm644 skills/narra/SKILL.md -t $out/share/narra/skills/narra
      install -Dm644 LICENSE README.md -t $out/share/doc/narra

      runHook postInstall
    '';

    doInstallCheck = true;
    installCheckPhase = ''
      runHook preInstallCheck

      export HOME=$(mktemp -d)
      export CC=${cc}
      $out/bin/narrac --version | grep -Fx '${source.version}'
      $out/bin/narrac --help >/dev/null

      sampleDir=$(mktemp -d)
      cat >"$sampleDir/hello.nra" <<'EOF'
      export function run(args: Array<string>): int {
        print("hello, narra")
        return 0
      }
      EOF
      $out/bin/narrac run "$sampleDir/hello.nra" | grep -Fx 'hello, narra'

      test -f $out/share/narra/narra.tmLanguage.json
      test -f $out/share/narra/skills/narra/SKILL.md
      test -f $out/share/doc/narra/LICENSE
      test -f $out/share/doc/narra/README.md

      runHook postInstallCheck
    '';

    meta = {
      description = "Compiled language with TypeScript-style syntax, Rust-style semantics, and memory safety without a garbage collector";
      homepage = "https://github.com/lxsmnsyc/narra";
      changelog = "https://github.com/lxsmnsyc/narra/releases/tag/v${source.version}";
      license = lib.licenses.mit;
      mainProgram = "narrac";
      maintainers = [
        {
          name = "mzwing";
        }
      ];
      platforms = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
    };
  }
