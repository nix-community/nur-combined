PORTNAME=	iis-honeypot
DISTVERSION=	1.0.3
CATEGORIES=	security net
MASTER_SITES=	GH
DISTNAME=	nemesiis-honeypot-${DISTVERSION}

MAINTAINER=	me@gnpk.zip
COMMENT=	Low-interaction IIS honeypot for defensive research and detection
WWW=		https://github.com/gncnpk/nemesiis-honeypot

LICENSE=	MIT
LICENSE_FILE=	${WRKSRC}/LICENSE

RUN_DEPENDS=	${PYTHON_PKGNAMEPREFIX}>=0:lang/python3

USES=		python:3.9+
USE_GITHUB=	yes
GH_ACCOUNT=	gncnpk
GH_PROJECT=	nemesiis-honeypot
GH_TAGNAME=	v${DISTVERSION}

NO_BUILD=	yes
NO_ARCH=	yes

PLIST_FILES=	bin/iis-honeypot \
		bin/iis-honeypot.py \
		bin/iis_fixtures.py \
		share/iis-honeypot/iisstart.png \
		share/iis-honeypot/iis-honeypot.conf.example \
		share/man/man1/iis-honeypot.1.gz \
		"@sample etc/iis-honeypot.conf.sample"

do-install:
	${INSTALL_SCRIPT} ${WRKSRC}/iis-honeypot.py ${STAGEDIR}${PREFIX}/bin/iis-honeypot.py
	${INSTALL_DATA} ${WRKSRC}/iis_fixtures.py ${STAGEDIR}${PREFIX}/bin/iis_fixtures.py
	${RLN} ${STAGEDIR}${PREFIX}/bin/iis-honeypot.py ${STAGEDIR}${PREFIX}/bin/iis-honeypot
	${MKDIR} ${STAGEDIR}${PREFIX}/share/iis-honeypot
	${INSTALL_DATA} ${WRKSRC}/iisstart.png ${STAGEDIR}${PREFIX}/share/iis-honeypot/iisstart.png
	${INSTALL_DATA} ${WRKSRC}/iis-honeypot.conf.example ${STAGEDIR}${PREFIX}/share/iis-honeypot/iis-honeypot.conf.example
	${INSTALL_DATA} ${WRKSRC}/iis-honeypot.conf.example ${STAGEDIR}${PREFIX}/etc/iis-honeypot.conf.sample
	${INSTALL_MAN} ${WRKSRC}/iis-honeypot.1 ${STAGEDIR}${PREFIX}/share/man/man1/iis-honeypot.1

.include <bsd.port.mk>
