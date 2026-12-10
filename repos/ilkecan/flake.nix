{
  description = "ilkecan's NUR repository";

  inputs = {
    nixpkgs.url = "nixpkgs-unstable";

    flake-parts = {
      url = "flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
  };

  outputs = inputs: inputs.flake-parts.lib.mkFlake { inherit inputs; } { imports = [ ./flake ]; };
}
