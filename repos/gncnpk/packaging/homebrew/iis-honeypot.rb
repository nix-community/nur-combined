class IisHoneypot < Formula
  desc "Low-interaction IIS honeypot for defensive research and detection"
  homepage "https://github.com/gncnpk/nemesiis-honeypot"
  url "https://github.com/gncnpk/nemesiis-honeypot/archive/refs/tags/v1.0.3.tar.gz"
  sha256 "e47ec4f2d4716d393502c8c771f6312bf0e74311f9c3013ae2a781d8ece7edf0"
  license "MIT"
  head "https://github.com/gncnpk/nemesiis-honeypot.git", branch: "main"

  depends_on "python@3.13"

  def install
    bin.install "iis-honeypot.py", "iis_fixtures.py"
    pkgshare.install "iisstart.png"
    cp "iis-honeypot.conf.example", pkgshare/"iis-honeypot.conf.example"
    man1.install "iis-honeypot.1" if File.exist?("iis-honeypot.1")
    doc.install "README.md", "SECURITY.md"
    # Config and logs go in var, writable, not etc which Homebrew manages.
    (var/"log").mkpath
    (etc/"iis-honeypot").mkpath
    unless (etc/"iis-honeypot/iis-honeypot.conf").exist?
      (etc/"iis-honeypot").install "iis-honeypot.conf.example" => "iis-honeypot.conf"
      inreplace etc/"iis-honeypot/iis-honeypot.conf",
                /^log_path = .*/,
                "log_path = #{var}/log/iis-honeypot.log"
    end
  end

  service do
    run [opt_bin/"iis-honeypot.py", "--config", etc/"iis-honeypot/iis-honeypot.conf"]
    keep_alive true
    working_dir var
    log_path var/"log/iis-honeypot.log"
    error_log_path var/"log/iis-honeypot.log"
  end

  def caveats
    <<~EOS
      Edit #{etc}/iis-honeypot/iis-honeypot.conf before enabling reporting.
      Reporting is off by default. Never commit API keys.
      Start with: brew services start iis-honeypot
      Logs: #{var}/log/iis-honeypot.log
      Default port is 8081.
    EOS
  end

  test do
    system "python3", "-c",
           "import pathlib; compile(pathlib.Path('#{bin}/iis-honeypot.py').read_text(), 'iis-honeypot.py', 'exec')"
  end
end
