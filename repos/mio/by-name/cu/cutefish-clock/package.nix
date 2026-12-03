{
  mkCutefishDerivation,
  cutefish-toolkit,
  icu,
  pipewire,
  tzdata,
}:

mkCutefishDerivation {
  pname = "cutefish-clock";

  postPatch = ''
    substituteInPlace src/world/citydatabase.cpp       --replace-fail /usr/share/zoneinfo ${tzdata}/share/zoneinfo
  '';

  extraBuildInputs = [
    cutefish-toolkit
    icu
    pipewire
  ];

  meta = {
    description = "World clock, alarms, stopwatch, and timers for Cutefish";
    mainProgram = "cutefish-clock";
  };
}
