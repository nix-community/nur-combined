# TODO use setup hooks if possible instead of explicit phases
# TODO failed to load modules: appmenu-gtk-module colorreload-gtk-module, window-decorations-gtk-module
# TODO thumbnails don't load
# TODO app runs slower than when built without nix
{
	lib,
	stdenv,
	fetchFromGitHub,
	fetchPnpmDeps,
	pnpmConfigHook,
	wrapGAppsHook4,
	# native build inputs
	rustPlatform,
	rustc,
	cargo,
	nodejs_22,
	pnpm_11,
	pkg-config,
	gst_all_1,
	# build inputs
	#librsvg,
	webkitgtk_4_1,
	aws-lc,
	#cargo-tauri
}:
let
	pnpm = pnpm_11;
	nodejs = nodejs_22;
	webkitgtk = webkitgtk_4_1;
in
stdenv.mkDerivation (finalAttrs: {
	pname = "flow-desktop";
	version = "0.1.0-beta4";
	src = fetchFromGitHub {
		owner = "Flow-Tube";
		repo = "Flow-Desktop";
		rev = "v${finalAttrs.version}";
		hash = "sha256-pC7eWBxsDpLUSQPjs7xd0uZHJ+ozGUxXM9NwpsjAUOU=";
	};

	nativeBuildInputs = [
		# rust backend
		rustc
		cargo
		pkg-config
		rustPlatform.cargoSetupHook
		# javascript frontend
		nodejs
		pnpm
		pnpmConfigHook
		#openssl
		wrapGAppsHook4
		gst_all_1.gst-plugins-base
		gst_all_1.gst-plugins-good
		gst_all_1.gst-plugins-bad
		gst_all_1.gst-libav
	];
	buildInputs = [
		#librsvg
		webkitgtk_4_1
		aws-lc
	];

	cargoRoot = "src-tauri/";
	cargoDeps = rustPlatform.fetchCargoVendor {
		inherit (finalAttrs) pname version src cargoRoot;
		hash = "sha256-Y/dF8kFjC4q3jqk936top0Hhpz4d8cB2cWF5IK/IMhc=";
	};
	pnpmDeps = fetchPnpmDeps {
		inherit (finalAttrs) pname version src;
		inherit pnpm;
		fetcherVersion = 5;
		hash = "sha256-89GJAS9uWHzgMN76uKgIAKGKEKkgBED4U4q2LtKQahY=";
	};

	shellHook = ''
		export XDG_DATA_DIRS="$GSETTINGS_SCHEMAS_PATH"
	'';
	checkPhase = ''
		pnpm test
	'';
	buildPhase = ''
		pnpm tauri build --no-bundle
	'';
	installPhase = ''
		mkdir --parents $out/bin/
		install -m 755 src-tauri/target/release/flow-desktop $out/bin/flow-desktop
	'';

	meta = {
		broken = true;
		description = "YouTube and YouTube Music client with local recommendation engine";
		homepage = "https://flow-tube.org/";
		downloadPage = "https://github.com/Flow-Tube/Flow-Desktop/releases";
		license = [ lib.licenses.gpl3Only ];
	};
})
