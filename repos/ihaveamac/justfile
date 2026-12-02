alias mm := merge-master
alias u := update

merge-master:
	git checkout master
	git merge staging
	git checkout staging
	git push origin master

update:
	nix flake update --commit-lock-file
	nix-update --version-regex='makerom-v(.*)' makerom
	nix-update --version-regex='ctrtool-v(.*)' ctrtool
	nix-update --version=branch wfs-tools
	nix-update --version=branch wfs-tools.wfslib
	nix-update --version=branch _3beans
	nix-update --version=branch lnshot
	nix-update --version=branch vanilla
	#nix-update --version=branch azahar-master
	nix-update --version=branch yt-dlp-master
	nix-update --version=branch noods
	nix-update --version=branch discordwikibot
	nix-update --version=branch evi --override-filename pkgs/evi/common.nix
	# needs fixing
	#nix-update opentmux
	nix-update gmodpatchtool
	nix-update vacuumtube
	nix-update retro-aim-server
	nix-update wheelwizard
	#nix-update thextech
	#nix-update --version=skip thextech-smbx
	#nix-update --version=skip thextech-aod
	python3 update-mediawiki.py

	nix-shell build-readme.nix
