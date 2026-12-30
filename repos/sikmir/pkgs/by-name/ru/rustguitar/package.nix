{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  alsa-lib,
  dbus,
  libGL,
  libxkbcommon,
  wayland,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "rustguitar";
  version = "0.1.29";

  src = fetchFromGitHub {
    owner = "askitcommv-bit";
    repo = "rustguitar";
    tag = "v${finalAttrs.version}";
    hash = "sha256-59s5QG+RNhiZOolvGQkE5AUWwGXaVUVeOuNL3LsXF2A=";
  };

  cargoHash = "sha256-oWEF9LcQXuJpGzLgUoIy/Z3v9aiKr8LrFUBKfzEHSHk=";

  nativeBuildInputs = [ pkg-config ];

  buildInputs = [ alsa-lib ];

  checkFlags = [
    "--skip=soundfonts::download::tests::http_end_to_end::a_mismatch_leaves_the_old_file_alone"
    "--skip=soundfonts::download::tests::http_end_to_end::installs_atomically_and_records_the_source"
    "--skip=soundfonts::download::tests::http_end_to_end::reports_http_and_network_failures"
  ];

  postFixup = ''
    patchelf $out/bin/rustguitar --add-rpath "${
      lib.makeLibraryPath [
        dbus
        libGL
        libxkbcommon
        wayland
      ]
    }"
  '';

  meta = {
    description = "Guitar tab editor and player";
    homepage = "https://github.com/askitcommv-bit/rustguitar";
    license = lib.licenses.lgpl21Plus;
    maintainers = [ lib.maintainers.sikmir ];
    mainProgram = "rustguitar";
  };
})
