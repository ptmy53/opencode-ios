# OpenCode Mobile (iOS 16 uyumlu)

OpenCode sunucusu için iOS 16+ üzerinde çalışan native SwiftUI istemcisi. TrollStore ile imzasız kurulabilir.

## Özellikler

- Sunucuya bağlanma (adres + isteğe bağlı şifre)
- Oturum listesi: oluşturma, silme, arama, yenileme
- Sohbet: mesaj gönderme, akış halinde yanıtları izleme (2 sn'de bir yenileme), çalışmayı durdurma
- Fotoğraf ve dosya ekleme (en fazla 12 MB)
- Model (AI) seçimi
- Markdown ve kod bloğu desteği
- Tema (sistem/açık/koyu) ve yazı boyutu ayarı

## Kurulum (TrollStore)

1. En son `OpenCodeMobile.ipa` dosyasını indirin: [doğrudan IPA bağlantısı](https://github.com/ptmy53/opencode-ios/releases/download/latest/OpenCodeMobile.ipa)
2. IPA dosyasını TrollStore ile açın (veya telefonda TrollStore → Install from URL ile bu bağlantıyı yapıştırın).

IPA bağlantısı sabittir; her yeni derleme aynı adrese yüklenir. `OpenCode-IPA-QR.png` dosyasındaki QR kodu okutarak da aynı adrese gidebilirsiniz.

## Sunucu bağlantısı

1. Bilgisayarda `server/start-opencode-phone.bat` dosyasını çalıştırın.
2. Telefon bilgisayarla aynı Wi-Fi ağında olsun.
3. Uygulamada ekranda yazan adresi ve şifreyi girin (şifre `server/opencode-password.txt` dosyasında saklanır).

Bir eşleştirme bağlantısı QR kodda `opencode-ios://pair?...` biçiminde gelirse uygulama doğrudan açılır ve sunucuyu kendisi eşleştirir. `https://` içeren QR kodlarını iOS her zaman Safari'de açar; bu değiştirilemez.

## Uzaktan bağlantı

Uygulama birden fazla sunucuyu kaydeder; üstteki sunucu menüsünden yerel ve uzak adres arasında geçiş yapabilirsiniz. Uzaktan erişim için sunucuyu dışarıya açmanız gerekir; iki güvenli seçenek:

- **VPN (önerilen):** Bilgisayara ve iPhone'a [Tailscale](https://tailscale.com) (veya NetBird) kurun. Telefondan bilgisayarın Tailscale IP'sini `http://100.x.y.z:4096` olarak girin. Port açmanız gerekmez.
- **Tünel:** Bilgisayarda `cloudflared tunnel --url http://localhost:4096` çalıştırın ve çıkan `https://...` adresini uygulamaya girin. Kalıcı adres için isimli tünel kullanın.

Sunucu şifresi erişimi korur; şifreyi kimseyle paylaşmayın. Yönlendirici portu açmak (port forwarding) mümkün ama önerilmez.

## Derleme

IPA, GitHub Actions ile macOS üzerinde otomatik üretilir (`.github/workflows/build-ipa.yml`). Her `main` push'unda imzasız bir IPA derlenir ve release olarak yayınlanır.

Yerel derleme için (Mac gerekir):

```bash
brew install xcodegen
xcodegen generate
xcodebuild -project OpenCodeMobile.xcodeproj -scheme OpenCodeMobile -sdk iphoneos -configuration Release CODE_SIGNING_ALLOWED=NO
```

## Sınırlamalar

- İzin istekleri (permission) ve form yanıtları henüz uygulamada gösterilmez; takılan bir çalışmayı masaüstünden yanıtlayabilirsiniz.
- Bildirim, widget, paylaşım eklentisi ve sesli görüşme yoktur.
- Hedef: iOS 16.0+ (test edilen: iOS 16.2).

## Not

Bu proje resmi OpenCode uygulamasının kopyası değildir; kişisel kullanım için resmi olmayan bir istemcidir. App Store'daki IPA şifreli (FairPlay) olduğu ve web arayüzü iOS 17.4+ istediği için arayüz yeniden yazılmıştır.
