{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  llvmPackages,
  openssl,
  wxwidgets_3_2,
  nix-update-script,
  runCommand,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "llpe";
  version = "0-unstable-2026-12-04";

  src = fetchFromGitHub {
    owner = "smowton";
    repo = "llpe";
    rev = "8905aeda642c5d7e5cd3fb757c3e9897b62d0028";
    hash = "sha256-LmckzcRVK0wf1ycXaSJZa92yrkvdjzUXDPwt2A0lNLI=";
  };

  sourceRoot = "source/llpe";

  patches = [ ./llvm-modern-cxx.patch ];

  nativeBuildInputs = [
    cmake
    llvmPackages.llvm
  ];

  buildInputs = [
    llvmPackages.llvm
    openssl
    wxwidgets_3_2
  ];

  cmakeFlags = [
    "-DCMAKE_POLICY_VERSION_MINIMUM=3.5"
    "-DLLVM_DIR=${llvmPackages.llvm.dev}/lib/cmake/llvm"
  ];

  passthru = {
    updateScript = nix-update-script { };
    tests.smoke = runCommand "llpe-smoke" { } ''
      cat > input.ll <<'EOF'
      define i32 @main() {
      entry:
        ret i32 0
      }
      EOF
      ${llvmPackages.llvm}/bin/opt \
        --load-pass-plugin=${finalAttrs.finalPackage}/lib/llpe/libLLVMLLPEDriver.so \
        --integrator-accept-all \
        -passes=llpe -S input.ll -o output.ll
      grep -q 'define i32 @main.old()' output.ll

      cat > no-main.ll <<'EOF'
      define i32 @first() {
      entry:
        ret i32 1
      }
      define i32 @second() {
      entry:
        ret i32 2
      }
      EOF
      ${llvmPackages.llvm}/bin/opt \
        --load-pass-plugin=${finalAttrs.finalPackage}/lib/llpe/libLLVMLLPEDriver.so \
        --integrator-accept-all \
        -passes=llpe -S no-main.ll -o no-main-output.ll
      grep -q 'define i32 @first.old()' no-main-output.ll
      grep -q 'define i32 @second.old()' no-main-output.ll
      mkdir -p "$out"
      touch "$out/passed"
    '';

    tests.semantics =
      runCommand "llpe-semantics"
        {
          nativeBuildInputs = [ llvmPackages.clang ];
        }
        ''
          clang=${llvmPackages.clang}/bin/clang
          opt=${llvmPackages.llvm}/bin/opt
          lli=${llvmPackages.llvm}/bin/lli
          plugin=${finalAttrs.finalPackage}/lib/llpe/libLLVMLLPEDriver.so

          check_case() {
            name="$1"
            expected="$2"
            "$clang" -O0 -Xclang -disable-O0-optnone -S -emit-llvm \
              "$name.c" -o "$name.ll"
            "$opt" --load-pass-plugin="$plugin" --integrator-accept-all \
              -passes=llpe -S "$name.ll" -o "$name.optimized.ll"
            for version in before after; do
              if [ "$version" = before ]; then
                input="$name.ll"
              else
                input="$name.optimized.ll"
              fi
              awk '/^define .*@main\(/ { in_main=1 } in_main { print } in_main && /^}/ { exit }' \
                "$input" > "$name.$version.main.ll"
            done
            if ! grep -Eq "^[[:space:]]+ret i32 $expected$" "$name.after.main.ll"; then
              echo "$name: LLPE did not reduce main to the expected constant return $expected" >&2
              exit 1
            fi
            before_instructions=$(awk '/^  / { count++ } END { print count+0 }' "$name.before.main.ll")
            after_instructions=$(awk '/^  / { count++ } END { print count+0 }' "$name.after.main.ll")
            if [ "$after_instructions" -ge "$before_instructions" ]; then
              echo "$name: LLPE did not reduce main instructions ($before_instructions to $after_instructions)" >&2
              exit 1
            fi
            set +e
            "$lli" "$name.ll"
            before=$?
            "$lli" "$name.optimized.ll"
            after=$?
            set -e
            if [ "$before" -ne "$expected" ] || [ "$after" -ne "$expected" ]; then
              echo "$name: expected exit status $expected, got $before before LLPE and $after after LLPE" >&2
              exit 1
            fi
          }

          cat > control-flow.c <<'EOF'
          int main(void) {
            int condition = 6 == 6;
            if (condition)
              return 20 + 17;
            return 3;
          }
          EOF
          check_case control-flow 37

          cat > memory-and-call.c <<'EOF'
          static int adjust(int value) {
            return value * 3;
          }
          int main(void) {
            int value = 7;
            return adjust(value);
          }
          EOF
          check_case memory-and-call 21

          cat > loop.c <<'EOF'
          int main(void) {
            int sum = 0;
            for (int i = 0; i <= 10; ++i)
              sum += i;
            return sum;
          }
          EOF
          check_case loop 55

          mkdir -p "$out"
          touch "$out/passed"
        '';
  };

  meta = {
    description = "Highly accurate partial evaluator for LLVM IR";
    homepage = "https://github.com/smowton/llpe";
    license = lib.licenses.gpl3Plus;
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
    maintainers = [ ];
  };
})
