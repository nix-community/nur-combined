let
  src = builtins.fetchTarball {
    url = "https://github.com/Moraxyc/nur-packages/archive/d55b97d15647049aab82d5c66903fe0e3acf3e9a.tar.gz";
    sha256 = "sha256-9bOqQUGyKSH9RakgcATtT+LsW1CA+IyyNKs5C+W+jwk=";
  };
in
{
  cities = builtins.fromJSON (builtins.readFile "${src}/cities.json");
  countries = builtins.fromJSON (builtins.readFile "${src}/countries.json");
}
