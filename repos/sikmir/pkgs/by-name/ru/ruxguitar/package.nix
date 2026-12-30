{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  alsa-lib,
  dbus,
  libxkbcommon,
  wayland,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "ruxguitar";
  version = "0.18.0";

  src = fetchFromGitHub {
    owner = "agourlay";
    repo = "ruxguitar";
    tag = "v${finalAttrs.version}";
    hash = "sha256-I0aolDyYl8TP/7MKaupQ66JlM27VEfdTVnjy+UHkrt8=";
  };

  cargoHash = "sha256-OLwwKkkj2MsGtSmWyG8p+GZjl/TzXV53zBHCCOay/Eo=";

  nativeBuildInputs = [ pkg-config ];

  buildInputs = [ alsa-lib ];

  checkFlags = [
    "--skip=ui::measure::tests::rendering::a_sign_is_drawn_at_the_start_of_its_measure_and_a_jump_at_the_end"
  ];

  postFixup = ''
    patchelf $out/bin/ruxguitar --add-rpath "${
      lib.makeLibraryPath [
        dbus
        libxkbcommon
        wayland
      ]
    }"
  '';

  meta = {
    description = "Guitar Pro tablature player";
    homepage = "https://github.com/agourlay/ruxguitar";
    license = lib.licenses.asl20;
    maintainers = [ lib.maintainers.sikmir ];
    mainProgram = "ruxguitar";
  };
})
