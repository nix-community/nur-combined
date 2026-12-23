# AccessiMind Reader for Nix

[English](#english) · [Türkçe](#türkçe)

## English

This NUR expression packages the upstream [1.1.4 TouchWiz preview](https://github.com/sarperarikan/AccessiMind-OS/releases/tag/reader-v1.1.4-touchwiz-preview) for x86-64 Linux. It downloads the prebuilt portable archive, checks its hash and keeps the bundled runtime in a private mount namespace. The download is about 866 MiB. Allow at least 5 GiB of free space.

From a checkout with Nixpkgs on NIX_PATH, run:

```sh
nix-build -A accessimind-reader-preview
./result/bin/accessimind-reader-preview --version
./result/bin/accessimind-reader-preview --doctor
./result/bin/accessimind-reader-preview
```

Use a regular account with user namespaces, a graphical desktop, AT-SPI, D-Bus and PulseAudio or PipeWire Pulse. X11 is recommended. Wayland keyboard shortcuts require a separately configured linda-keyd service. The launcher adapts the upstream startup checks for Nix. The doctor command checks the bundled executable on disk. It does not verify that desktop speech works. Touchpad navigation requires a compatible device readable by the active user.

## Türkçe

Bu NUR tarifi, x86-64 Linux için AccessiMind Reader 1.1.4 TouchWiz ön sürümünün taşınabilir arşivini indirir ve özetini doğrular. Yaklaşık 866 MiB indirme ve en az 5 GiB boş alan gerekir. Yukarıdaki komutları NIX_PATH içinde Nixpkgs tanımlı bir kullanıcı hesabıyla çalıştırın.

Kullanıcı ad alanları, grafik masaüstü, AT-SPI, D-Bus ve PulseAudio veya PipeWire Pulse gerekir. X11 önerilir. Wayland kısayolları için linda-keyd ayrıca yapılandırılmalıdır. Tanılama komutu okuyucu dosyasını kontrol eder. Sesli okumayı ayrıca sınayın. Dokunmatik yüzey komutları, etkin kullanıcının okuyabildiği uyumlu bir aygıt gerektirir.

## Licensing

The packaging files in this repository are MIT licensed. The upstream reader is GPL-2.0-or-later. Bundled dependencies retain their own licenses. See the upstream source release and bundled notices.
