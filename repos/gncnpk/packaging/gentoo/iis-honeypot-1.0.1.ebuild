# Copyright 2026 Gavin Phratsachack
# Distributed under the terms of the GNU General Public License v2

EAPI=8

PYTHON_COMPAT=( python3_{11..14} )
inherit python-single-r1 systemd

DESCRIPTION="Low-interaction IIS honeypot for defensive research and detection"
HOMEPAGE="https://github.com/gncnpk/nemesiis-honeypot"
SRC_URI="https://github.com/gncnpk/nemesiis-honeypot/archive/refs/tags/v${PV}.tar.gz -> ${P}.tar.gz"
S="${WORKDIR}/nemesiis-honeypot-${PV}"

LICENSE="MIT"
SLOT="0"
KEYWORDS="~amd64 ~arm64"
REQUIRED_USE="${PYTHON_REQUIRED_USE}"
RDEPEND="${PYTHON_DEPS}"
DEPEND="${RDEPEND}"

src_install() {
	python_doscript iis-honeypot.py
	python_domodule iis_fixtures.py
	dosym iis-honeypot.py /usr/bin/iis-honeypot
	insinto /usr/share/iis-honeypot
	doins iisstart.png iis-honeypot.conf.example
	insinto /etc
	newins iis-honeypot.conf.example iis-honeypot.conf
	fperms 0600 /etc/iis-honeypot.conf
	dodoc README.md SECURITY.md
	doman iis-honeypot.1
	systemd_dounit packaging/iis-honeypot.service
}

pkg_postinst() {
	elog "Run: iis-honeypot --port 8081"
	elog "Config: /etc/iis-honeypot.conf, reporting off by default."
	elog "systemd: systemctl enable --now iis-honeypot"
}
