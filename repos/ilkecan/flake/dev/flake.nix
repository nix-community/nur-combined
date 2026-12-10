{
  description = "Inputs for the dev partition of ilkecan's NUR repository";

  inputs = {
    nixpkgs.url = "nixpkgs-unstable";

    git-hooks = {
      url = "git-hooks";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nur = {
      url = "flake:nur?dir=ci";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  # Keep empty. Partitions expose their outputs through `partitionedAttrs`.
  outputs = _: { };
}
