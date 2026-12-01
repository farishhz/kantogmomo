# Kantong Momo — Sumber Aplikasi Flutter

Direktori ini berisi kode sumber penuh aplikasi Android **Kantong Momo** (`id.apps.kantongmomo`, versi `1.0.0`).

## Struktur Direktori

- `lib/core/` — Tema bersih bergaya TransGood, primitif UI minimalis, bilah navigasi flat, lokalisasi ID/EN, dan dialog Backup Kustom.
- `lib/widgets/` — Animasi *trim-path* `KineticSplashCanvas` dan input AI *morphing* `PromptInput`.
- `lib/screens/` — Beranda, Layanan, Web Apps, File Server SFTP, Asisten AI, Semua Server, Server Tools, Terminal SSH, dan Pengaturan.
- `lib/services/` — Klien SSH/SFTP (`dartssh2`), klien HTTP/SSE **9router**, OpenCode SSH, PIN PBKDF2, SSH Key Ed25519, dan ekspor konfigurasi `AES-256-GCM`.
- `android/` — Konfigurasi Gradle (AGP 9 / Java 21), aturan ProGuard/R8, 3 widget layar utama Momo, dan Quick Settings Tile.

## Perintah Cepat

```bash
flutter pub get
flutter analyze --no-fatal-infos
flutter test
flutter build apk --release
```
