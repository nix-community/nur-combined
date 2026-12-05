{
  writers,
}:
(writers.writePython3Bin "sievectl" {
  libraries =
    ps:
    (with ps; [
      managesieve
    ]);
  flakeIgnore = [
    "E501" # Line length
  ];
} (builtins.readFile ./sievectl.py)).overrideAttrs
  (old: {
    meta = (old.meta or { }) // {
      description = "Machine-first ManageSieve CLI based on managesieve python library";
    };
  })
