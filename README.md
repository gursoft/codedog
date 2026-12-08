# CodeDog 🐶

![CodeDog](assets/logo/codedog_logo_full.jpg)

CodeDog, Android ve iOS için tek kod tabanıyla (Flutter) yazılmış bir **PHP editörü + FTP istemcisi**dir.

## Özellikler

| Özellik | Nerede |
|---|---|
| Birden fazla FTP / FTPS / FTPES sunucusu | `lib/screens/servers_screen.dart`, `profile_edit_screen.dart` |
| Bilgiler şifreli saklanır (Android Keystore + EncryptedSharedPreferences, iOS Keychain) | `lib/services/secure_store.dart` |
| PHP renklendirme (PHP + çevresindeki HTML) | `lib/editor/php_highlighter.dart` |
| Renk ayarları (açık ve koyu tema için ayrı ayrı, canlı önizlemeli) | Ayarlar → Renk ayarları |
| Kod tamamlama (anahtar kelime, ~250 fonksiyon, sınıf, değişken, kod parçacıkları), ayarlardan aç/kapa | `lib/editor/code_editor.dart` |
| Satır numarası, otomatik girinti, geri al / yinele, bul, mobil sembol çubuğu | `code_editor.dart`, `editor_screen.dart` |
| Klasörleri içerikleriyle birlikte yükleme ve indirme (özyinelemeli) | `lib/services/ftp_service.dart` |
| Telefondaki dosya ve klasörleri seçip FTP ile gönderme | Telefon sekmesi → uzun bas → ☁️ |
| Dosya türüne göre global ikonlar (Seti / VS Code tarzı) | `lib/widgets/common.dart` (`file_icon` paketi) |
| Açık / koyu / sistem teması | Ayarlar → Tema |
| Türkçe / İngilizce: telefon diline göre otomatik, bayraklarla elle seçim | `lib/l10n/strings.dart`, Ayarlar → Dil |

## Kurulum

Gerekli: Flutter 3.24 veya üstü. iOS için ayrıca macOS ve Xcode.

```bash
cd codedog
./setup.sh        # platform klasörleri, izinler, ikonlar, paketler
flutter run       # bağlı telefonda / emülatörde çalıştırır
```

`setup.sh` şunları yapar:
1. `flutter create` ile `android/` ve `ios/` klasörlerini oluşturur (`lib/` klasörüne dokunmaz).
2. Android izinlerini kopyalar (`platform_overrides/android/AndroidManifest.xml`).
3. Android `minSdk` değerini 23 yapar.
4. macOS'ta iOS `Info.plist` dosyasına şu ayarları ekler: uygulama adı, Dosyalar uygulamasında görünme, yerel ağ izni metni, TR/EN dilleri.
5. `flutter pub get` komutunu çalıştırır ve logodan uygulama ikonlarını üretir.

Yayın paketi: `flutter build apk --release --no-tree-shake-icons` / `flutter build ipa --no-tree-shake-icons` (`file_icon` paketi yüzünden `--no-tree-shake-icons` gerekli).

## Kullanım

- **Sunucular**: `+` ile sunucu ekleyin. Kaydetmeden önce "Bağlantıyı test et" düğmesini kullanabilirsiniz. Sunucuya dokunarak dosyalarını gezin.
  - PHP / metin dosyasına dokununca dosya editörde açılır. 💾 düğmesi dosyayı doğrudan sunucuya kaydeder.
  - Bir öğeye uzun basınca çoklu seçim açılır. Seçilen dosya ve klasörler indirilebilir veya silinebilir.
  - "Yükle" düğmesinin üç seçeneği vardır: dosya seçmek, telefondan klasör seçmek veya çalışma alanından seçmek.
- **Telefon**: CodeDog çalışma alanı. ⋮ → "Telefondan klasör aç" ile başka bir klasör açabilirsiniz.
  - Uzun basıp birden fazla dosya veya klasör seçin. ☁️ → sunucu seç → hedef klasöre girin → **Buraya yükle**.
  - İndirilenler `Çalışma alanı/Downloads/<sunucu adı>/` klasörüne kaydedilir.
  - iOS'ta çalışma alanı **Dosyalar** uygulamasında "CodeDog" adıyla görünür. Klasörleri oraya sürükleyerek de ekleyebilirsiniz.

## Notlar

- **Android 11+**: Telefonun genel klasörlerini okumak için "Tüm dosyalara erişim" (`MANAGE_EXTERNAL_STORAGE`) izni istenir. Google Play bu izin için gerekçe formu ister. Yalnızca çalışma alanını kullanacaksanız izni manifest dosyasından kaldırabilirsiniz.
- **iOS**: Sistem, seçilen klasöre geçici erişim verir. Kalıcı çalışma için klasörü CodeDog çalışma alanına kopyalamak en güvenli yoldur.
- **FTP motoru**: `ftpconnect` paketi pasif modda çalışır. Pakete erişen tek dosya `lib/services/ftp_service.dart` dosyasıdır. Paket sürümü değişirse yalnızca bu dosyanın güncellenmesi yeterlidir.
- **Çok büyük dosyalar** (yaklaşık 1 MB üstü), her tuşta yeniden renklendirildiği için editörde yavaş açılabilir.
- **SFTP (SSH)** desteklenmez. Gerekirse `dartssh2` paketi ile ikinci bir servis olarak eklenebilir.

## Logo

`assets/logo/` klasöründeki dosyalar:
- `codedog_logo_full.jpg`: orijinal logo (yazılı)
- `codedog_icon_1024.png`: uygulama ikonu (köpek, yazısız kırpım)
- `codedog_foreground_1024.png`: Android adaptive icon ön planı (güvenli alana sığdırılmış)
- `codedog_mark.png`: uygulama içi küçük logo
- `alternatif/`: ilk taslak logo (kullanılmıyor)

Logoyu değiştirirseniz `dart run flutter_launcher_icons` komutunu yeniden çalıştırın.

## Proje yapısı

```
lib/
  main.dart                 tema, dil, sağlayıcılar
  l10n/strings.dart         TR / EN metinler
  models/ftp_profile.dart
  services/
    ftp_service.dart        bağlantı, listeleme, özyinelemeli yükle/indir
    secure_store.dart       şifreli profil deposu
    workspace.dart          yerel çalışma alanı, izinler
  state/
    settings.dart           tema, dil, editör ve renk ayarları
    profiles.dart
  editor/
    php_highlighter.dart    renklendirici
    php_language.dart       anahtar kelimeler, fonksiyonlar, parçacıklar
    code_editor.dart        editör bileşeni + tamamlama
  screens/                  ana ekran, sunucular, uzak/yerel gezgin, editör, ayarlar
  widgets/common.dart       dosya ikonları, diyaloglar, ilerleme penceresi
```
