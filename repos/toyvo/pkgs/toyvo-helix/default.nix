{
  pkgs,
  lib,
  helix,
  writeTextDir,
  ...
}:

let
  inputs = (import ../../.tack) { };
  ourLib = import ../../lib { inherit inputs lib; };
  configDir = writeTextDir ".config/helix/config.toml" ''
    theme = "default"

    [editor]
    line-number = "relative"
    bufferline = "always"
    cursorline = true
    color-modes = true

    [editor.cursor-shape]
    insert = "bar"
    normal = "block"
    select = "underline"

    [editor.file-picker]
    hidden = false

    [editor.indent-guides]
    render = true
    character = "│"
  '';
in

ourLib.mkWrappedProgram pkgs {
  name = "toyvo-helix";
  package = helix;
  binaryName = "hx";
  inherit configDir;
  extraBinaries = [ "helix" ];
}
