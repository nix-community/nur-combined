{
	lib,
	rustPlatform,
	fetchFromGitHub,
	pkg-config,
	xz,
	zstd,
	sqlite,
	libarchive,
	brotli,
}:
let
	release = builtins.fromJSON (builtins.readFile ./source.json);
in
rustPlatform.buildRustPackage {
	pname = "noxi";
	inherit (release) version;
	src = fetchFromGitHub {
		owner = "SINGH-RAJVEER";
		repo = "noxios";
		inherit (release) rev hash;
	};

	# A local lock file keeps restricted NUR evaluation independent of fetching.
	cargoLock.lockFile = ./Cargo.lock;

	# Allow the upstream -Zpolonius=next flag with Nixpkgs' stable rustc.
	env.RUSTC_BOOTSTRAP = 1;

	cargoBuildFlags = [ "--package" "noxi-cli" ];
	cargoTestFlags = [ "--package" "noxi-cli" ];

	nativeBuildInputs = [ pkg-config ];
	buildInputs = [ xz zstd sqlite libarchive brotli ];

	meta = {
		description = "Preview evaluator of noxi, a Rust Nix-compatible package manager";
		homepage = "https://github.com/SINGH-RAJVEER/noxios";
		license = lib.licenses.gpl3Only;
		mainProgram = "noxi";
		platforms = [ "x86_64-linux" ];
	};
}
