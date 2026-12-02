{
  lib,
  stdenv,
  python,
  cmake,
  ninja,
  dotnet,
  src,
  version,
  zigArchive,
  imgui,
  ryubing,
  vulkanHeaders ? null,
  shaders,
}:
# Everything tools/setup_acnh.py's tools stage would download or pip-install on
# the player's machine, staged into the checkout the launcher runs from:
#
#   private/venv                            the setup's Python venv (capstone 5.0.7, ...)
#   private/third_party/Vulkan-Headers-*    its shader/module headers
#   private/third_party/imgui               the settings screen (IMGUI pin)
#   private/third_party/ryubing             the shader translator's sources (RYUBING pin)
#   private/build/spirv_harness/bin         the translator, built (shaders.nix)
#   tools/zig                               the zig that compiles the game's library, trimmed
#
# The setup skips a stage whose output is already there, so a first run needs no
# network for any of this; only the game's own build still runs.
let
  # tools/fetch_zig.py's --trim: the four targets' libc headers, compiler-rt and
  # the standard library, plus sizes.txt, which prepare's check_toolchain reads.
  zig = lib.optionalAttrs (zigArchive != null) (
    stdenv.mkDerivation {
      pname = "projectdodo-zig";
      version = "0.17.0";
      src = zigArchive;
      nativeBuildInputs = [ python ];
      dontConfigure = true;
      dontBuild = true;
      installPhase = ''
        runHook preInstall
        cp -r . $out
        chmod -R u+w $out
        python ${src}/tools/fetch_zig.py --trim $out
        runHook postInstall
      '';
    }
  );
in
stdenv.mkDerivation {
  pname = "projectdodo-tools";
  inherit version;

  dontUnpack = true;
  dontConfigure = true;
  dontBuild = true;

  nativeBuildInputs = [ python ];

  installPhase = ''
    runHook preInstall

    mkdir -p $out/private/third_party $out/private/build $out/tools

    # --system-site-packages: the packages are the Python environment's.
    python -m venv --system-site-packages $out/private/venv
    # The setup runs the venv's cmake and ninja from private/venv/bin.
    mkdir -p $out/private/venv/bin
    cat > $out/private/venv/bin/cmake <<EOF
    #!${stdenv.shell}
    exec ${cmake}/bin/cmake "\$@"
    EOF
    cat > $out/private/venv/bin/ninja <<EOF
    #!${stdenv.shell}
    exec ${ninja}/bin/ninja "\$@"
    EOF
    chmod +x $out/private/venv/bin/cmake $out/private/venv/bin/ninja

    cp -r ${imgui} $out/private/third_party/imgui
    cp -r ${ryubing} $out/private/third_party/ryubing
    ${lib.optionalString (vulkanHeaders != null) ''
      cp -r ${vulkanHeaders} $out/private/third_party/Vulkan-Headers-1.4.357
    ''}

    mkdir -p $out/private/build/spirv_harness
    cp -r ${shaders}/bin $out/private/build/spirv_harness/bin

    # The preparation (acnh_prepare, the launcher's Prepare page) runs a native
    # tools/shaders/spirv_harness, not the setup's `dotnet <dll>`. The same
    # harness behind a shim that starts it with Nix's .NET runtime.
    mkdir -p $out/tools/shaders
    cat > $out/tools/shaders/spirv_harness <<EOF
    #!${stdenv.shell}
    exec ${dotnet}/bin/dotnet ${shaders}/bin/Release/net10.0/spirv_harness.dll "\$@"
    EOF
    chmod +x $out/tools/shaders/spirv_harness

    ${lib.optionalString (zigArchive != null) ''
      cp -r ${zig} $out/tools/zig
    ''}

    runHook postInstall
  '';

  meta = {
    description = "Project Dodo's setup tools, staged for an offline first run";
    homepage = "https://github.com/Nycolazs/ProjectDodo";
    license = lib.licenses.gpl3Plus;
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
  };
}
