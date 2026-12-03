let
  src = builtins.fetchTarball {
    url = "https://github.com/Moraxyc/nur-packages/archive/2256281c5fd9dc3e794fb04a6a3804fec20d980d.tar.gz";
    sha256 = "sha256-30NtX010oIy+CidFDPUYQXGvAApSPvEICq4Jrqh7UE0=";
  };
in
{
  cities = builtins.fromJSON (builtins.readFile "${src}/cities.json");
  countries = builtins.fromJSON (builtins.readFile "${src}/countries.json");
}
