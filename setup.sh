#!/usr/bin/env bash
# CodeDog kurulum betiği: Android/iOS platform klasörlerini oluşturur ve ayarlar.
set -euo pipefail
cd "$(dirname "$0")"

# 1) Platform klasörleri (mevcut lib/ ve pubspec.yaml'a dokunmaz)
flutter create --org com.gursoft --project-name codedog --platforms android,ios .

# 2) Android izinleri + uygulama adı
cp platform_overrides/android/AndroidManifest.xml android/app/src/main/AndroidManifest.xml

# 3) Android minSdk 23 (şifreli depolama için)
for f in android/app/build.gradle android/app/build.gradle.kts; do
  [ -f "$f" ] && sed -i.bak -E 's/minSdk( =|) *flutter\.minSdkVersion/minSdk\1 23/' "$f" && rm -f "$f.bak"
done

# 3b) iOS: yalnızca iPhone (iPad desteği kapalı)
[ -f ios/Runner.xcodeproj/project.pbxproj ] && sed -i.bak 's/TARGETED_DEVICE_FAMILY = "1,2";/TARGETED_DEVICE_FAMILY = 1;/g' ios/Runner.xcodeproj/project.pbxproj && rm -f ios/Runner.xcodeproj/project.pbxproj.bak

# 4) iOS Info.plist ayarları (yalnızca macOS'ta)
PLIST=ios/Runner/Info.plist
if command -v /usr/libexec/PlistBuddy >/dev/null 2>&1; then
  pb() { /usr/libexec/PlistBuddy -c "$1" "$PLIST" 2>/dev/null || true; }
  pb "Set :CFBundleDisplayName CodeDog"
  pb "Add :UIFileSharingEnabled bool true"
  pb "Add :LSSupportsOpeningDocumentsInPlace bool true"
  pb "Add :NSLocalNetworkUsageDescription string CodeDog, yerel ağdaki FTP sunucularına bağlanmak için ağ erişimi ister."
  pb "Add :ITSAppUsesNonExemptEncryption bool false"
  # file_picker eklentisinin bağlı kütüphaneleri için zorunlu izin açıklamaları
  pb "Add :NSPhotoLibraryUsageDescription string CodeDog, seçtiğiniz fotoğraf ve dosyaları FTP sunucunuza yükleyebilmek için galeriye erişir."
  pb "Add :NSCameraUsageDescription string CodeDog, dosya seçerken kamera ile çekim yapmanıza izin vermek için kameraya erişir."
  pb "Add :NSMicrophoneUsageDescription string CodeDog, dosya seçicide video çekimi için mikrofona erişir."
  pb "Add :NSAppleMusicUsageDescription string CodeDog, seçtiğiniz ses dosyalarını yükleyebilmek için medya arşivine erişir."
  pb "Add :CFBundleLocalizations array"
  pb "Add :CFBundleLocalizations:0 string tr"
  pb "Add :CFBundleLocalizations:1 string en"
fi

# 5) Paketler + uygulama ikonu
flutter pub get
dart run flutter_launcher_icons || echo "ikon üretimi atlandı"

echo "Hazır. Çalıştırmak için: flutter run"
