_: prev: {
  age = prev.callPackage ./. { inherit (prev) age; };
}
