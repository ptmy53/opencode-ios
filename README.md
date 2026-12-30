<div align="center">

  <img src="OpenCodeMobile/Resources/Assets.xcassets/Logo.imageset/logo.png" alt="OpenCode Mobile" width="160">

  # OpenCode Mobile

  **OpenCode sunucusu için iOS 16+ üzerinde çalışan native SwiftUI istemcisi. İmzasız IPA, TrollStore ile kurulur.**  
  **Native SwiftUI client for the OpenCode server, running on iOS 16+. Unsigned IPA, installed with TrollStore.**

  <img src="https://img.shields.io/github/stars/ptmy53/opencode-ios?style=flat&label=stars&labelColor=555555&color=dfb317&logo=github&logoColor=white" alt="stars">
  <img src="https://img.shields.io/github/downloads/ptmy53/opencode-ios/total?style=flat&label=downloads&labelColor=555555&color=4c1" alt="downloads">
  <img src="https://img.shields.io/github/v/release/ptmy53/opencode-ios?style=flat&label=latest&labelColor=555555&color=007ec6" alt="latest release">
  <img src="https://img.shields.io/github/forks/ptmy53/opencode-ios?style=flat&label=forks&labelColor=555555&color=007ec6&logo=github&logoColor=white" alt="forks">
  <img src="https://img.shields.io/badge/licence-MIT-007ec6?style=flat&labelColor=555555" alt="licence MIT">
  <img src="https://img.shields.io/badge/platform-iOS%2016%2B%20%C2%B7%20TrollStore-2eb851?style=flat&labelColor=555555" alt="platform iOS 16+ · TrollStore">

  <img src="https://img.shields.io/badge/made%20by-ptmy53-ff69b4?style=flat&labelColor=555555" alt="made by ptmy53">
  <a href="https://github.com/ptmy53"><img src="https://img.shields.io/github/followers/ptmy53?label=Follow%20%40ptmy53&style=social" alt="Follow @ptmy53 on GitHub"></a>

  <br>

  <a href="https://github.com/ptmy53/opencode-ios/releases/latest/download/OpenCodeMobile.ipa"><b>⬇️ En son sürümü indir (OpenCodeMobile.ipa) / Download the latest build</b></a>

</div>

---

## 🇹🇷 Türkçe

### OpenCode Mobile nedir?

OpenCode Mobile, bilgisayarınızda çalışan [OpenCode](https://opencode.ai) sunucusuna iPhone veya iPad'inizden bağlanmanızı sağlayan yerel bir SwiftUI istemcisidir. Sunucudaki oturumları listeler, yeni sohbet açar, mesaj gönderir ve ajanın yanıtlarını, araç çağrılarını, izin isteklerini ve form sorularını doğrudan telefondan yönetmenize izin verir. Sunucu şifreleri iOS Anahtar Zinciri'nde saklanır; tüm trafik kendi sunucunuzla telefonunuz arasındadır.

Uygulama App Store'daki resmi OpenCode uygulamasının kopyası değildir; kişisel kullanım için yeniden yazılmış resmi olmayan bir istemcidir. App Store IPA'sı şifreli (FairPlay) olduğu ve web arayüzü iOS 17.4+ istediği için arayüz yerel SwiftUI ile yeniden yazılmıştır.

### Özellikler

- **Sunucu yönetimi:** Birden fazla sunucu kaydı, adres + isteğe bağlı şifre ile bağlanma, bağlantı testi; şifreler iOS Anahtar Zinciri'nde saklanır.
- **Oturumlar:** Oturum listesi oluşturma, silme, arama ve yenileme; gruplanmış liste ve animasyonlu çalışma göstergeleri.
- **Sohbet:** Mesaj gönderme, akan yanıtları izleme (kısa aralıklı yoklama, yanıtlar 1–2 saniyede görünür), çalışmayı durdurma; kart tabanlı modern arayüz, gradyan arka planlar ve zengin mesaj balonları.
- **İzin istekleri:** Sunucunun sorduğu izinler sohbet içinde gösterilir; **İzin Ver / Her Zaman / Reddet** doğrudan telefondan yanıtlanır. Onay bekleyen sohbetler oturum listesinde işaretlenir.
- **Form soruları:** Sunucunun sorduğu formlar (metin, sayı, seçenek, çoklu seçim, evet/hayır) telefon ekranından yanıtlanabilir.
- **Markdown:** Kalın, eğik, satır içi kod, bağlantılar; dil etiketli ve kopyalanabilir kod blokları; katlanabilir düşünme süreci; araç özetleri.
- **Görseller:** Tam ekran görüntüleyici (yakınlaştırma, kaydırma, çift dokunma, paylaşım) ve bellek önbelleği.
- **Ekler ve giriş:** Fotoğraf, video ve dosya ekleri (en fazla 12 MB), sesle yazma, kamera ve QR ile eşleştirme.
- **Model ve görünüm:** Model (AI) seçimi, tema (sistem/açık/koyu) ve yazı boyutu ayarı.
- **Bildirimler:** Arka plan yenileme ve bildirim sesi.
- **Çoklu dil:** Arayüz İngilizce, Türkçe, Almanca ve Basitleştirilmiş Çince dillerine yerelleştirilmiştir.

### Kurulum (TrollStore)

1. En son `OpenCodeMobile.ipa` dosyasını indirin: [doğrudan indirme bağlantısı](https://github.com/ptmy53/opencode-ios/releases/latest/download/OpenCodeMobile.ipa)
2. IPA dosyasını TrollStore ile açın (veya TrollStore → **Install from URL** ile bağlantıyı yapıştırın).
3. Uygulamayı açın ve sunucu adresinizi girin.

İndirme bağlantısı sabittir ve her zaman en son sürüme gider. QR kodu okutarak da aynı adrese ulaşabilirsiniz:

<p align="center">
  <img src="docs/OpenCode-IPA-QR.png" alt="OpenCode Mobile IPA QR" width="160">
</p>

### Sunucu bağlantısı

1. Bilgisayarda `server/start-opencode-phone.bat` dosyasını çalıştırın.
2. Telefon bilgisayarla aynı Wi-Fi ağında olsun.
3. Uygulamada ekranda yazan adresi ve şifreyi girin (şifre `server/opencode-password.txt` dosyasında saklanır).

Bir eşleştirme bağlantısı QR kodda `opencode-ios://pair?...` biçiminde gelirse uygulama doğrudan açılır ve sunucuyu kendisi eşleştirir. `https://` içeren QR kodlarını iOS her zaman Safari'de açar; bu değiştirilemez.

### Uzaktan bağlantı

Uygulama birden fazla sunucuyu kaydeder; üstteki sunucu menüsünden yerel ve uzak adres arasında geçiş yapabilirsiniz. Uzaktan erişim için sunucuyu dışarıya açmanız gerekir; iki güvenli seçenek:

- **VPN (önerilen):** Bilgisayara ve iPhone'a [Tailscale](https://tailscale.com) (veya NetBird) kurun. Telefondan bilgisayarın Tailscale IP'sini `http://100.x.y.z:4096` olarak girin. Port açmanız gerekmez.
- **Tünel:** Bilgisayarda `cloudflared tunnel --url http://localhost:4096` çalıştırın ve çıkan `https://...` adresini uygulamaya girin. Kalıcı adres için isimli tünel kullanın.

Sunucu şifresi erişimi korur; şifreyi kimseyle paylaşmayın. Yönlendirici portu açmak (port forwarding) mümkün ama önerilmez.

### Derleme

IPA, GitHub Actions ile macOS üzerinde otomatik üretilir (`.github/workflows/build-ipa.yml`). Her `main` push'unda imzasız bir IPA derlenir ve sürüm etiketiyle (`v1.0.<çalışma_no>`) release olarak yayınlanır.

Yerel derleme için (Mac gerekir):

```bash
brew install xcodegen
xcodegen generate
xcodebuild -project OpenCodeMobile.xcodeproj -scheme OpenCodeMobile -sdk iphoneos -configuration Release CODE_SIGNING_ALLOWED=NO
```

### Sınırlamalar

- Gerçek zamanlı akış (SSE) yerine kısa aralıklı yoklama kullanılır; yanıtlar 1–2 saniye içinde görünür.
- Widget, paylaşım eklentisi ve sesli görüşme yoktur.
- Hedef: iOS 16.0+ (test edilen: iOS 16.2).

### Sürüm notları

Her derlemede eklenen özellikler **[Releases](https://github.com/ptmy53/opencode-ios/releases)** sayfasında yayınlanır.

### Lisans

MIT — ayrıntılar için [LICENSE](./LICENSE) dosyasına bakın.

---

## 🇬🇧 English

### What is OpenCode Mobile?

OpenCode Mobile is a native SwiftUI client that connects your iPhone or iPad to the [OpenCode](https://opencode.ai) server running on your computer. It lists server sessions, starts new chats, sends messages and lets you handle the agent's responses, tool calls, permission requests and form questions directly from the phone. Server passwords are stored in the iOS Keychain; all traffic stays between your phone and your own server.

This app is not a copy of the official OpenCode app on the App Store; it is an unofficial client rewritten for personal use. Because the App Store IPA is encrypted (FairPlay) and the web interface requires iOS 17.4+, the interface was rewritten in native SwiftUI.

### Features

- **Server management:** Multiple saved servers, connect with address + optional password, connection test; passwords are stored in the iOS Keychain.
- **Sessions:** Create, delete, search and refresh sessions; grouped list and animated working indicators.
- **Chat:** Send messages, follow streaming responses (short-interval polling, responses appear within 1–2 seconds), stop work; card-based modern UI, gradient backgrounds and rich message bubbles.
- **Permission requests:** Permissions asked by the server appear inside the chat; **Allow / Always / Deny** are answered directly from the phone. Chats waiting for approval are marked in the session list.
- **Form questions:** Forms requested by the server (text, number, option, multi-select, yes/no) can be answered on the phone screen.
- **Markdown:** Bold, italic, inline code, links; syntax-labelled copyable code blocks; collapsible thinking process; tool summaries.
- **Images:** Full-screen viewer (zoom, pan, double-tap, share) and memory cache.
- **Attachments and input:** Photo, video and file attachments (up to 12 MB), voice typing, camera and QR pairing.
- **Model and appearance:** Model (AI) picker, theme (system/light/dark) and font size settings.
- **Notifications:** Background refresh and notification sound.
- **Localization:** Interface localized into English, Turkish, German and Simplified Chinese.

### Install (TrollStore)

1. Download the latest `OpenCodeMobile.ipa`: [direct download link](https://github.com/ptmy53/opencode-ios/releases/latest/download/OpenCodeMobile.ipa)
2. Open the IPA with TrollStore (or TrollStore → **Install from URL** and paste the link).
3. Open the app and enter your server address.

The download link is fixed and always points to the latest build. You can also reach the same address by scanning the QR code:

<p align="center">
  <img src="docs/OpenCode-IPA-QR.png" alt="OpenCode Mobile IPA QR" width="160">
</p>

### Server connection

1. Run `server/start-opencode-phone.bat` on your computer.
2. Keep the phone on the same Wi-Fi network as the computer.
3. Enter the address and password shown in the app (the password is stored in `server/opencode-password.txt`).

If a pairing link arrives in a QR code as `opencode-ios://pair?...`, the app opens directly and pairs the server itself. QR codes containing `https://` are always opened in Safari by iOS; this cannot be changed.

### Remote connection

The app stores multiple servers; switch between local and remote addresses from the server menu at the top. Remote access requires exposing the server; two secure options:

- **VPN (recommended):** Install [Tailscale](https://tailscale.com) (or NetBird) on the computer and the iPhone. Enter the computer's Tailscale IP as `http://100.x.y.z:4096` in the app. No port forwarding needed.
- **Tunnel:** Run `cloudflared tunnel --url http://localhost:4096` on the computer and enter the resulting `https://...` address in the app. Use a named tunnel for a permanent address.

The server password protects access; never share it. Router port forwarding is possible but not recommended.

### Build

The IPA is built automatically on macOS by GitHub Actions (`.github/workflows/build-ipa.yml`). Every push to `main` builds an unsigned IPA and publishes it as a release tagged `v1.0.<run_number>`.

For a local build (Mac required):

```bash
brew install xcodegen
xcodegen generate
xcodebuild -project OpenCodeMobile.xcodeproj -scheme OpenCodeMobile -sdk iphoneos -configuration Release CODE_SIGNING_ALLOWED=NO
```

### Limitations

- Short-interval polling is used instead of real-time streaming (SSE); responses appear within 1–2 seconds.
- No widget, share extension or voice call support.
- Target: iOS 16.0+ (tested: iOS 16.2).

### Release notes

Features added in each build are published on the **[Releases](https://github.com/ptmy53/opencode-ios/releases)** page.

### License

MIT — see [LICENSE](./LICENSE) for details.
