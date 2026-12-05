{
  fetchFromGitHub,
  projectdodo-launcher,
  withLlpe ? false,
  fetchurlAria2,
  baseNsp ? fetchurlAria2 {
    name = "Animal_Crossing_New_Horizons__01006F8002326000__v0_.nsp";
    url = "https://ia600904.us.archive.org/12/items/animal-crossing-new-horizons-01006-f-8002326000v-0/Animal%20Crossing%20New%20Horizons%20%5B01006F8002326000%5D%5Bv0%5D.nsp";
    hash = "sha256-eQN/g5G7+/fKlyX5KHx5Kirk5vNDZOTgdiWG+f10v5Q=";
  },
  keys ? fetchFromGitHub {
    owner = "AfterHrs";
    repo = "prodkeys";
    rev = "2992bc31895df705cccd57d820d76527b33a4b8a";
    hash = "sha256-z84ckiBKTNSofs9FbUfRVKNWeEnvFg/yhboeTpVgs+4=";
  },
  updateNsp ? fetchurlAria2 {
    url = "https://ia600403.us.archive.org/28/items/v-animal_crossing_new_horizons_v2228224/v-animal_crossing_new_horizons_v2228224.nsp";
    hash = "sha256-T6ll/GngJnxuRzl6fdLIHHhkf6igit37uu4tdFgU4RQ=";
  },
}:
projectdodo-launcher.override {
  withPlayer = true;
  inherit withLlpe;
  game = {
    inherit
      baseNsp
      keys
      updateNsp
      ;
  };
}
