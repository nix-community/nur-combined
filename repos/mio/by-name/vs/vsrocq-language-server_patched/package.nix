{
  fetchFromGitHub,
  fetchFromGitLab,
  lib,
  rocqPackages,
}:

let
  # 2.4.3 is the newest version selected by nixpkgs for Rocq 9.3, but that
  # release does not compile against Rocq 9.3's changed Context API. Build the
  # newer upstream release while reusing nixpkgs' OCaml package set and hooks.
  ocamlPackages = rocqPackages.rocq-core.ocamlPackages;
  upstream = rocqPackages.vsrocq-language-server.override { version = "2.4.3"; };

  # VsRocq 2.5.1 uses memprof-limits 0.3.0. Nixpkgs' 0.2.1 is marked broken
  # on OCaml 5 and does not compile with the changed OCaml 5.5 Memprof API.
  memprof-limits = ocamlPackages.memprof-limits.overrideAttrs (old: {
    version = "0.3.0";
    src = fetchFromGitLab {
      owner = "gadmm";
      repo = "memprof-limits";
      tag = "v0.3.0";
      hash = "sha256-k/uB1jDQtE/PkVPU8zg8cpOmlPttTWVpKerQ0HuWfuI=";
    };
    nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [ ocamlPackages.cppo ];
    meta = (old.meta or { }) // {
      broken = false;
    };
  });
in
upstream.overrideAttrs (old: {
  pname = "vsrocq-language-server-patched";
  version = "2.5.1";
  src = fetchFromGitHub {
    owner = "rocq-prover";
    repo = "vsrocq";
    rev = "v2.5.1";
    hash = "sha256-4s0L0JHUR7u5wvhexIG7SduJlq4LKejjX2bkIipvNXw=";
  };
  sourceRoot = "source/language-server";
  buildInputs = (old.buildInputs or [ ]) ++ [
    memprof-limits
    ocamlPackages.ppx_blob
  ];

  meta = (old.meta or { }) // {
    broken = false;
    description = "VsRocq language server 2.5.1 with Rocq 9.3 compatibility";
  };
})
