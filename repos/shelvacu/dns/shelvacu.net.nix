{ dnsData, ... }: {
  vacu.liamMail = true;
  vacu.ns.vanity = 4;
  A = dnsData.propA;
  subdomains.www.A = dnsData.propA;
}
