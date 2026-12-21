{
  requireFileT,
  runCommand,
  p7zip,
}:
let
  gameArchive = requireFileT {
    id = "0e1610f5c681bbe8e908ddb7f73dc890899994f4";
    hash = "sha256-AIMhGx3ntK2e3tGreKeuNX4VW7xrn7XtdZB7RTs/364=";
  };
in
runCommand "gtav2699-unpacked"
  {
    nativeBuildInputs = [ p7zip ];
    src = gameArchive;
  }
  ''
    mkdir -p "$out"
    7z x -y -p"$(cat "$src/password.txt")" \
      "-o$out" "$src/GTAVSP.7z"
  ''
