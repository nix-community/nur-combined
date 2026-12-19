(define-module (iis-honeypot)
  #:use-module (guix packages)
  #:use-module (guix download)
  #:use-module (guix build-system python)
  #:use-module (guix licenses)
  #:use-module (gnu packages python))

(define-public iis-honeypot
  (package
    (name "iis-honeypot")
    (version "1.0.3")
    (source
     (origin
       (method url-fetch)
       (uri (string-append
             "https://github.com/gncnpk/nemesiis-honeypot/archive/refs/tags/v"
             version ".tar.gz"))
       (sha256
        (base32 "1w7dwzndi0d7w8x03hzr251ygw1b67v73iy808skjvbiskrc8zp4"))))
    (build-system python-build-system)
    (arguments
     '(#:phases
       (modify-phases %standard-phases
         (delete 'check)
         (replace 'install
           (lambda* (#:key outputs #:allow-other-keys)
             (let* ((out (assoc-ref outputs "out"))
                    (bin (string-append out "/bin"))
                    (share (string-append out "/share/iis-honeypot")))
               (install-file "iis-honeypot.py" bin)
               (install-file "iis_fixtures.py" bin)
               (chmod (string-append bin "/iis-honeypot.py") #o755)
               (symlink (string-append bin "/iis-honeypot.py")
                        (string-append bin "/iis-honeypot"))
               (install-file "iisstart.png" share)
               (install-file "iis-honeypot.conf.example" share)
               #t))))))
    (native-inputs (list python-hatchling))
    (home-page "https://github.com/gncnpk/nemesiis-honeypot")
    (synopsis "Low-interaction IIS honeypot for defensive research and detection")
    (description
     "Low-interaction honeypot that emulates a default Microsoft IIS site.
It does not run Windows, .NET, or IIS, and it never executes request
content. It logs every request as JSON, flags likely exploit attempts,
and can optionally report attacker IP addresses to AbuseIPDB and
Spamhaus. Reporting is off by default.")
    (license expat)))
