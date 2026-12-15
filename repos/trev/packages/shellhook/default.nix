{
  getForgejoFlake,
  system,
}:
let
  base =
    (getForgejoFlake {
      url = "https://trev.zip/llc/shellHook";
      rev = "f9f58a17f5cdd6727f7293257929fc5bdbba2e39"; # v0.8.1
      hash = "sha256-F9dUkPxj8UHKEGvZ9mh035MPvuc7yuFHRdY/sUNQBoI=";
    }).packages."${system}".default;
in
base.overrideAttrs (old: {
  patches = (old.patches or [ ]) ++ [ ./test-deadline.diff ];
})
