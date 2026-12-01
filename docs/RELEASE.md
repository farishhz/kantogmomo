# Panduan Build & Rilis — Kantong Momo

Panduan standar untuk mengompilasi APK rilis dan menerbitkan **GitHub Release** bergaya TransGood (lengkap dengan verifikasi ukuran berkas dan checksum SHA-256).

---

## 1. Memastikan Versi Rilis

Perbarui nomor versi secara konsisten sebelum rilis baru:
- `app/pubspec.yaml` (`version: X.Y.Z+BUILD`)
- `CHANGELOG.md` & `app/play_store/release-notes.txt`
- Label versi di `app/lib/screens/about_screen.dart`, `settings_screen.dart`, dan `diagnostics_screen.dart`

---

## 2. Build APK Rilis

### Opsi A — Otomatis via GitHub Actions (Disarankan)
Setiap push ke branch `main` (atau *workflow dispatch* manual) menjalankan `.github/workflows/flutter.yml` pada **Java 21 + Flutter stable**:
1. `flutter pub get`
2. `flutter analyze --no-fatal-infos`
3. `flutter test`
4. `flutter build apk --release` → mengunggah artifact `kantong-momo-apk` (`app-release.apk`).

### Opsi B — Build Lokal
```bash
cd app
flutter pub get
flutter analyze --no-fatal-infos
flutter test
flutter build apk --release
```
*(Bila `app/android/key.properties` tersedia, Gradle memakai keystore rilis Anda; jika tidak ada, Gradle otomatis memakai debug keystore untuk build pribadi.)*

---

## 3. Menerbitkan GitHub Release

Setelah commit terbaru masuk ke `main` dan build GitHub Actions lulus, jalankan skrip rilis otomatis dari root repositori (Windows PowerShell + GitHub CLI `gh`):

```powershell
powershell -ExecutionPolicy Bypass -File scripts/publish-release.ps1 -Version 1.0.0
```

Skrip tersebut akan:
1. Mengunduh artifact `app-release.apk` terbaru dari GitHub Actions yang lulus.
2. Menyimpannya sebagai `Kantong-Momo-v1.0.0.apk` dan menghitung checksum `SHA-256`.
3. Membuat tag git `v1.0.0`, mendorong tag ke `origin`, dan menerbitkan GitHub Release lengkap dengan catatan rilis + berkas `.apk` dan `.sha256`.
