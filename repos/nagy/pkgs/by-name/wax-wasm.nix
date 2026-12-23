{
  lib,
  fetchFromGitHub,
  nix-update-script,
  ocamlPackages,
  installAgentSkills,
  python3,
}:

ocamlPackages.buildDunePackage {
  pname = "wax-wasm";
  version = "0-unstable-2026-12-22";

  __structuredAttrs = true;
  strictDeps = true;

  src = fetchFromGitHub {
    owner = "ocsigen";
    repo = "wax";
    rev = "e784398afc6b794912d1f9530a9728dd753518be";
    hash = "sha256-ngEAGT1k1BPqJp7Ko09igb2ytsKvz7Zpi9CipEkZCAU=";
  };

  # The tree holds two opam packages: the tool and the libraries it uses.
  # Building only the former leaves its wax_conversion library out of the build.
  dunePackages = [
    "wax"
    "wax-lib"
  ];

  # menhir runs the .mly rules; cmdliner generates the installed shell
  # completions and man page.
  nativeBuildInputs = [
    installAgentSkills
    python3
  ]
  ++ (with ocamlPackages; [
    menhir
    cmdliner
  ]);

  buildInputs = with ocamlPackages; [
    menhirLib
    # The vendored stele generator links against menhirSdk.
    menhirSdk
    sedlex
    cmdliner
    re
    yojson
    lsp
    jsonrpc
    dune-build-info
  ];

  doCheck = true;

  passthru.updateScript = nix-update-script { extraArgs = [ "--version=branch" ]; };

  meta = {
    description = "Compiler toolchain for Wax, a Rust-like syntax for WebAssembly";
    homepage = "https://github.com/ocsigen/wax";
    license = lib.licenses.asl20;
    mainProgram = "wax";
    maintainers = with lib.maintainers; [ nagy ];
    platforms = lib.platforms.unix;
  };
}
