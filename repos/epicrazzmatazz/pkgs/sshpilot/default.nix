{
	lib,
	python3Packages,
	fetchFromGitHub,
	wrapGAppsHook4,
	gobject-introspection,
	gtk4,
	vte-gtk4,
	libadwaita,
	gtksourceview4,
}:
python3Packages.buildPythonPackage (finalAttrs: {
	pname = "sshpilot";
	version = "6.6.4";
	src = fetchFromGitHub {
		owner = "mfat";
		repo = "sshpilot";
		rev = "v${finalAttrs.version}";
		hash = "sha256-d0K3axU5SPij1FB8AOcf0lapexvh/r2e5qbRL7g5AQ0=";
	};

	pyproject = true;
	build-system = with python3Packages; [
		setuptools
	];
	dependencies = with python3Packages; [
		pygobject3
		pycairo
		cryptography
		keyring
		psutil
		certifi
		pyyaml
		pykeepass
		fonttools
	];
	nativeBuildInputs = [
		wrapGAppsHook4
		gobject-introspection
	];
	buildInputs = [
		gtk4
		vte-gtk4
		libadwaita
		gtksourceview4
	];

	# TODO tests do not seem to run during build?
	doCheck = true;
	nativeCheckInputs = with python3Packages; [
		pytest
		pytest-cov
		pytest-xdist
		jsonschema
		paramiko
	];

	postInstall = ''
		install -m 755 $src/run.py $out/bin/sshpilot
	'';

	meta = {
		description = "User-friendly, cross-platform SSH client & connection manager";
		homepage = "https://sshpilot.app/";
		downloadPage = "https://github.com/mfat/sshpilot/";
		license = lib.licenses.gpl3Only;
	};
})
