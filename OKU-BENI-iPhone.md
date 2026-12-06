# Kod Rutin – iPhone (iPhone 7 Plus / iOS 15) kurulumu

Bu klasör Mac olmadan iPhone uygulaması üretmek için hazırlandı. Uygulamanın içi Android'dekiyle **aynı** (`KodRutin/index.html`); iPhone'a özel kısım sadece `ViewController.swift` (bildirim, konum, veri yedeği köprüsü).

> Not: Bu proje yazıldığı ortamda derlenemedi (Mac/Xcode yok). İlk derlemede hata çıkarsa GitHub'daki hata günlüğünü bana yapıştır, düzeltirim.

## 1) Derleme (bulut Mac, ücretsiz)
1. https://github.com adresinde ücretsiz hesap aç, **New repository** ile yeni bir depo oluştur (Public ya da Private olur).
2. Bu zip'i çıkar. Klasörün **içindekileri** (`.github`, `KodRutin`, `project.yml`, …) depoya yükle: **Add file → Upload files** ve dosyaları sürükle.
   - `.github` klasörü görünmüyorsa Windows'ta "gizli öğeleri göster"i aç.
   - Olmazsa: **Add file → Create new file**, adına `.github/workflows/build-ipa.yml` yaz ve bu dosyanın içeriğini yapıştır.
3. Depoda **Actions** sekmesine gir → **Build IPA** → **Run workflow**. (Dosya yüklenince kendiliğinden de başlar.) 4-8 dakika sürer.
4. Yeşil tik gelince çalıştırmaya tıkla, en altta **Artifacts → KodRutin-ipa** dosyasını indir. Zip'in içinden `KodRutin.ipa` çıkar.
   Kırmızı çarpı olursa hatanın yazdığı adımı aç, günlüğü kopyala.

## 2) Telefona kurulum (Windows)
1. **Sideloadly** programını indir (sideloadly.io). iTunes ve iCloud'un **Apple'ın sitesindeki** sürümleri de kurulu olmalı (Microsoft Store sürümü olmaz).
2. iPhone'u USB ile bağla, "Bu bilgisayara güven"i onayla.
3. Sideloadly'de `KodRutin.ipa` dosyasını ver, Apple kimliğini yaz (ana hesabın yerine ikinci bir Apple kimliği kullanmak daha rahat), **Start**'a bas.
4. Telefonda **Ayarlar → Genel → VPN ve Cihaz Yönetimi** → kendi Apple kimliğine dokun → **Güven**.
5. Uygulamayı aç, bildirim ve konum izinlerini ver. Ayarlar sekmesinden Gemini anahtarını yaz.

## Bilmen gerekenler
- **Ücretsiz Apple kimliğiyle uygulama 7 gün çalışır.** Süre dolunca aynı IPA'yı Sideloadly ile tekrar yüklersen veriler korunur (aynı uygulama kimliği).
- **Alarmlar iPhone'da bildirim olarak gelir** (ses + titreşim). Android'deki gibi sürekli çalan alarm yok. Telefon sessizdeyse ses çalmaz.
- iPhone aynı anda en fazla **60 bildirim** kurar; bu yaklaşık 2 günlük alarma denk gelir. Uygulamayı en az 2 günde bir aç, her açışta liste yenilenir.
- Takvime aktarma (.ics) ve yedek dosyası düğmeleri iPhone sürümünde yok; veriler telefonda ayrıca güvenle saklanır.
