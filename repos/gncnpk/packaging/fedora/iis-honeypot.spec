Name:           iis-honeypot
Version:        1.0.3
Release:        1%{?dist}
Summary:        Low-interaction IIS honeypot for defensive research and detection

License:        MIT
URL:            https://github.com/gncnpk/nemesiis-honeypot
Source0:        https://github.com/gncnpk/nemesiis-honeypot/archive/refs/tags/v%{version}.tar.gz

BuildArch:      noarch
Requires:       python3
BuildRequires:  systemd-rpm-macros

%description
Low-interaction IIS honeypot for defensive research and detection.
No Windows, no .NET, no code execution. Logs requests, flags exploit
attempts, and can report attacker IPs to AbuseIPDB and Spamhaus.
Reporting is off by default.

%prep
%autosetup -n nemesiis-honeypot-%{version}

%build
# Nothing to build, Python script

%install
install -Dm755 iis-honeypot.py %{buildroot}%{_bindir}/iis-honeypot.py
%{_bindir}/iis_fixtures.py
install -Dm644 iis_fixtures.py %{buildroot}%{_bindir}/iis_fixtures.py
install -Dm644 iisstart.png %{buildroot}%{_datadir}/iis-honeypot/iisstart.png
install -Dm600 iis-honeypot.conf.example %{buildroot}%{_sysconfdir}/iis-honeypot.conf
install -Dm644 packaging/iis-honeypot.service %{buildroot}%{_unitdir}/iis-honeypot.service
install -Dm644 README.md %{buildroot}%{_docdir}/%{name}/README.md
install -Dm644 SECURITY.md %{buildroot}%{_docdir}/%{name}/SECURITY.md

%post
%systemd_post iis-honeypot.service

%preun
%systemd_preun iis-honeypot.service

%postun
%systemd_postun_with_restart iis-honeypot.service

%files
%license LICENSE
%doc README.md SECURITY.md
%{_bindir}/iis-honeypot.py
%{_bindir}/iis_fixtures.py
%{_datadir}/iis-honeypot/iisstart.png
%config(noreplace) %attr(0600,root,root) %{_sysconfdir}/iis-honeypot.conf
%{_unitdir}/iis-honeypot.service

%changelog
* Fri Dec 11 2026 Gavin Phratsachack <me@gnpk.zip> - 1.0.3-1
- Find iisstart.png next to script and in share directory
- Add PyPI, Scoop, winget, Nix, Snap, Homebrew packaging

* Fri Dec 11 2026 Gavin Phratsachack <me@gnpk.zip> - 1.0.0-1
- First packaged release
