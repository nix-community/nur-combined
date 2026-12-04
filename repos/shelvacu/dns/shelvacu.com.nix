{
  dns,
  dnsData,
  lib,
  vaculib,
  outerConfig,
  ...
}:
let
  s = v: [ v ];
  inherit (dns.lib.combinators) host;
  inherit (dnsData)
    propA
    solisA
    doA
    cloudns
    ;
  # which domains to allow dmarc reports.
  # ex: _dmarc.dis8.net TXT has "rua=rua-reports@shelvacu.com", reports will only be sent if shelvacu.com allows them
  # allow all domains configured in this repo, and one level of subdomain (ideally all but thats hard, this should be good enough)
  allow_report_domains = lib.pipe outerConfig.vacu.dns [
    lib.attrNames
    (
      list:
      list
      ++ [
        "theviolincase.com"
        "violingifts.com"
      ]
    )
    (lib.concatMap (domain: [
      domain
      "*.${domain}"
    ]))
  ];
in
{
  vacu.liamMail = true;
  A = propA;
  subdomains = {
    # keep-sorted start ignore_prefixes=" block=yes
    "*.prophecy".A = propA;
    "*.solis".A = solisA;
    "2e14".A = propA;
    _atproto.TXT = s "did=did:plc:oqenurzqeji6ulii3myxls64";
    "_report._dmarc".subdomains = vaculib.mapNamesToAttrsConst {
      TXT = s "v=DMARC1";
    } allow_report_domains;
    actual.A = propA;
    "admin.garage.prophecy".A = propA;
    autoconfig.A = doA;
    awoo.A = s "45.142.157.71";
    baregit.A = propA;
    copy.A = propA;
    copyparty.A = propA;
    coturn.A = propA;
    couch.A = propA;
    couchdb.A = propA;
    dav-experiment.A = propA;
    dwabtit.A = propA;
    dynrecords.NS = dnsData.cloudnsNS;
    f.A = propA;
    fdroid.A = propA;
    files.A = propA;
    ft.subdomains = {
      "*".A = s "45.87.250.193";
      _acme-challenge.CNAME = s "17aa43aa-9295-4522-8cf2-b94ba537753d.auth.acme-dns.io.";
    };
    id.A = propA;
    imap.A = doA;
    inv6.A = propA;
    java-files.CNAME = s "powerhouse.dyn.74358228.xyz.";
    jelly.A = propA;
    jellyfin.A = propA;
    jf.A = propA;
    jobs.A = propA;
    lazy-share.A = propA;
    mail.A = doA;
    "mailjet._2a63b1df".TXT = s "2a63b1df1ccb26117f3c73439791a27e";
    matrix-rtc.A = propA;
    matrix-test.NS = [
      "pns51.cloudns.net."
      "pns52.cloudns.net."
      "pns53.cloudns.net."
      "pns54.cloudns.net."
    ];
    matrix.A = propA;
    mc.SRV = [
      {
        service = "minecraft";
        proto = "tcp";
        port = 25565;
        target = "powerhouse.dyn.74358228.xyz.";
      }
    ];
    mumble.A = propA;
    nitter.A = propA;
    nixcache.A = propA;
    ns-savm = host "205.201.63.132" "2602:fce8:106:10::4";
    ns1 = host cloudns.pns51.ipv4 cloudns.pns51.ipv6;
    ns2 = host cloudns.pns52.ipv4 cloudns.pns52.ipv6;
    ns3 = host cloudns.pns53.ipv4 cloudns.pns53.ipv6;
    ns4 = host cloudns.pns54.ipv4 cloudns.pns54.ipv6;
    pbx = host "205.201.63.134" "2602:fce8:106:10::6";
    powerhouse.CNAME = s "powerhouse.dyn.74358228.xyz.";
    prop.CNAME = s "prophecy";
    prophecy.A = propA;
    prophecy.subdomains."*".A = propA;
    radicale.A = propA;
    "s3.garage.prophecy".A = propA;
    savm.NS = s "ns-savm.shelvacu.com.";
    servacu.A = s "167.99.161.174";
    smtp.A = doA;
    sol.CNAME = s "solis";
    solis.A = solisA;
    syncthing.A = propA;
    tpictures = host "205.201.63.130" "2602:fce8:106:10::2";
    vaultwarden.A = propA;
    www.A = propA;
    xs.A = solisA;
    # keep-sorted end
  };
}
