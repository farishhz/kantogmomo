<p align="center">
  <img src="app/assets/icon/momo.png" width="112" height="112" alt="Logo Kantong Momo">
</p>

<h1 align="center">Kantong Momo</h1>

<p align="center">
  <b>Satu kantong untuk seluruh server Linux, VPS, dan node Proxmox Anda.</b><br>
  100% Lokal · SSH/SFTP Langsung · Proxmox VE · AI 9router · Tanpa Tracking · 60 FPS
</p>

<p align="center">
  <img alt="Versi" src="https://img.shields.io/badge/Versi-1.0.0-18181B">
  <img alt="Flutter" src="https://img.shields.io/badge/Flutter-3.x-0275C4?logo=flutter&logoColor=white">
  <img alt="Android" src="https://img.shields.io/badge/Android-API%2024%2B-00A19A?logo=android&logoColor=white">
  <img alt="Privasi" src="https://img.shields.io/badge/Tracking-Nol-E30A16">
</p>

<p align="center">
  <a href="#pratinjau-antarmuka">Pratinjau</a> ·
  <a href="#kapabilitas-inti">Kapabilitas</a> ·
  <a href="#integrasi-ai-9router">AI 9router</a> ·
  <a href="#arsitektur-privasi">Privasi</a> ·
  <a href="#perintah-pengembangan">Pengembangan</a> ·
  <a href="#peta-dokumentasi">Dokumentasi</a>
</p>

---

<p align="center">
  <img src="docs/social-preview.png" alt="Kantong Momo — Banner Momo" width="100%">
</p>

## Pratinjau Antarmuka

<p align="center">
  <img src="docs/screenshots/06-host-vault.png" width="18%" alt="Host Vault Login SSH">
  <img src="docs/screenshots/01-dashboard.png" width="18%" alt="Beranda & Telemetri 3-Kolom">
  <img src="docs/screenshots/04-all-servers.png" width="18%" alt="Kontrol Hub & Proxmox VE">
  <img src="docs/screenshots/02-ai-chat.png" width="18%" alt="Asisten AI 9router">
  <img src="docs/screenshots/07-terminal.png" width="18%" alt="Terminal SSH Ghostty Style">
</p>

<p align="center">
  <img src="docs/screenshots/03-file-browser.png" width="18%" alt="File Server SFTP">
  <img src="docs/screenshots/05-settings.png" width="18%" alt="Pengaturan Minimalis">
</p>

---

## Filosofi Produk

**Kantong Momo** (`id.apps.kantongmomo`) dibangun dengan disiplin antarmuka bersih bergaya **TransGood**: latar terang `#F4F4F5` dengan kartu hairline `#FFFFFF`, tipografi lokal `Plus Jakarta Sans` tanpa *network font fetch*, 5 banner ilustrasi 3D plush Momo kontekstual, bilah navigasi flat edge-to-edge 5 tab (**Beranda · Kontrol · File · AI · Terminal**), serta *splash screen* kinetik vektor *trim-path* 60 FPS yang di-pre-cache agar mulus sejak frame pertama.

Seluruh koneksi berjalan langsung dari perangkat Android Anda menuju server target — baik di **jaringan LAN lokal**, **mesh Tailscale (`100.x.x.x`)**, maupun **IP publik** — tanpa backend perantara.

---

## Kapabilitas Inti

- **Host Vault 2-Langkah & Server Switcher Instan:** Daftar server tersimpan sebagai beranda login (ketuk 1x langsung sambung), input 1-baris `user@host:port` (mendukung tempel langsung `ssh user@host -p 22`), preset `LAN / Tailscale / Publik`, serta pindah server instan langsung dari header Beranda.
- **Beranda Telemetri 3-Kolom & Brankas Snippet:** Strip telemetri CPU, RAM, dan Disk dalam 1 kartu terpadu beserta **Brankas Snippet** untuk menyimpan & menjalankan perintah shell favorit 1-ketuk, ditambah **Backup Kustom** per server (`vzdump` atau skrip pribadi).
- **Hub Kontrol Infrastruktur (`Layanan · Docker · Web · Proxmox`):**
  - **Proxmox VE Cepat (`qm` & `pct`):** Deteksi otomatis node Proxmox, daftar KVM VM & LXC Container, serta aksi Start, Shutdown, Reboot, dan Stop 1-ketuk tanpa perlu token REST terpisah.
  - **Layanan `systemd`:** Tabel ringkas status unit dengan tombol restart 1-ketuk dan pemantau log `journalctl`.
  - **Docker Manager & Web Apps:** Kelola container/image/compose dan preview aplikasi web internal via **SSH local port forwarding**.
- **File Server SFTP Ramah Non-Root:** Mulai dari `$HOME`, pencarian cepat, antrean upload/download (jeda & lanjutkan), editor teks remote dengan deteksi konflik, kompresi/ekstraksi arsip, dan trash per user (`~/.kantongmomo_trash`).
- **Terminal SSH Penuh (`Ghostty/Termius Style`):** Tab Terminal 1-ketuk bergaya konsol gelap `#0F0F12`, terlindung penuh `SafeArea` agar tidak pernah terhalang navigasi HP, lengkap dengan bar tombol ekstra (`Esc`, `Tab`, `Ctrl`, `Alt`, panah) dan `tmux`.
- **Pusat Operasi & 3 Widget Native Android:** Log Viewer, Process Manager (proteksi PID kritis), VPS Doctor (skor 0–100), Audit Keamanan, SSL Monitor, plus 3 widget layar utama *frosted-light* Momo dan Quick Settings Tile.

---

## Integrasi AI 9router

Tab **AI** hadir dengan tampilan editorial tenang dan komponen input *morphing* (`PromptInput`):
- **9router / OpenAI-Compatible (Default):** Atur **Base URL** dan **API Key** langsung di aplikasi (tersimpan terenkripsi di Android Keystore). Daftar model otomatis dimuat dari `GET {baseUrl}/models`.
- **Streaming & Kontrol Penalaran:** Mendukung streaming SSE real-time, tombol *Stop*, pengatur `reasoning_effort` (`Low`, `Medium`, `Max Effort`), lampiran gambar (*vision* base64) & file teks, serta eksekusi blok perintah `bash` ke SSH dengan konfirmasi eksplisit.
- **Mode Ganda:** Dapat beralih ke **OpenCode SSH** kapan saja dari panel konfigurasi AI.

---

## Arsitektur Privasi

| Aspek | Implementasi di Kantong Momo |
| :--- | :--- |
| **Penyimpanan Kredensial** | Password SSH, kunci privat Ed25519, & API Key 9router dienkripsi melalui `FlutterSecureStorage` (Android Keystore) dengan `android:allowBackup="false"`. |
| **Verifikasi Host SSH** | *Trust On First Use* (TOFU) host-key pinning; dialog verifikasi muncul pada host baru dan menolak sidik jari yang berubah. |
| **Kunci Aplikasi & Ekspor** | PIN di-hash dengan `PBKDF2-HMAC-SHA256` + salt acak 16-byte (`Random.secure()`). Cadangan konfigurasi terenkripsi `AES-256-GCM` (150.000 iterasi). |
| **Trafik Jaringan** | Zero analytics, zero telemetry, zero remote font/update check. Koneksi hanya ke server SSH & endpoint 9router pilihan Anda. |

---

## Perintah Pengembangan

```bash
# Masuk ke direktori aplikasi Flutter
cd app

# Pasang dependensi
flutter pub get

# Analisis statis & pengujian unit
flutter analyze --no-fatal-infos
flutter test

# Bangun APK rilis Android
flutter build apk --release
```

Berkas APK hasil kompilasi berada di `app/build/app/outputs/flutter-apk/app-release.apk`. Untuk build otomatis tanpa memasang Android SDK secara lokal, jalankan workflow **Build Kantong Momo APK** di tab **GitHub Actions**.

---

## Peta Dokumentasi

- [Arsitektur Sistem](docs/ARCHITECTURE.md) — diagram lapisan Flutter, SSH/SFTP, Proxmox, 9router, dan jembatan Android native.
- [Panduan Penggunaan](docs/USER_GUIDE.md) — langkah setup Host Vault, Proxmox, Tailscale, dan AI 9router.
- [Kebijakan Privasi](docs/PRIVACY.md) — rincian data lokal, enkripsi Keystore, dan izin Android.
- [Panduan Rilis](docs/RELEASE.md) — alur kompilasi APK, checksum SHA-256, dan penerbitan GitHub Release.
- [Peta Jalan Fitur](app/ROADMAP.md) · [Catatan Rilis](CHANGELOG.md) · [Keamanan](SECURITY.md) · [Kontribusi](CONTRIBUTING.md)

---

## Lisensi

Proyek ini dirilis di bawah lisensi **MIT** — lihat berkas [LICENSE](LICENSE).
