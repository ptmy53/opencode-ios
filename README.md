# OpenCode Mobile (iOS 16 uyumlu)

OpenCode sunucusunun web arayüzünü tam ekran gösteren, iOS 16+ için yazılmış native SwiftUI kabuğu. Orijinal iOS uygulaması da aynı web arayüzünü kullandığı için görünüm birebir aynıdır; bu kabuk sayesinde iOS 16.2'de de çalışır.

## Kurulum (TrollStore)

1. Releases sayfasından en son `OpenCodeMobile.ipa` dosyasını indirin.
2. IPA dosyasını TrollStore ile açın (veya telefonda TrollStore → Install from URL ile release bağlantısını yapıştırın).

## Sunucu bağlantısı

1. Bilgisayarda `server/start-opencode-phone.bat` dosyasını çalıştırın.
2. Telefon bilgisayarla aynı Wi-Fi ağında olsun.
3. Uygulamada ekranda yazan sunucu adresini girin (örnek: `192.168.1.33:4096`).

## Derleme

IPA, GitHub Actions ile macOS üzerinde otomatik üretilir (`.github/workflows/build-ipa.yml`). Her `main` push'unda imzasız bir IPA derlenir ve release olarak yayınlanır.

Yerel derleme için (Mac gerekir):

```bash
brew install xcodegen
xcodegen generate
xcodebuild -project OpenCodeMobile.xcodeproj -scheme OpenCodeMobile -sdk iphoneos -configuration Release CODE_SIGNING_ALLOWED=NO
```

## Notlar

- Hedef: iOS 16.0+ (test edilen: iOS 16.2).
- Bu proje resmi OpenCode uygulamasının kopyası değildir; kişisel kullanım için resmi olmayan bir istemci kabuğudur.
- App Store'daki IPA şifreli (FairPlay) olduğu için doğrudan yamalanamaz; bu yüzden istemci yeniden yazılmıştır.
