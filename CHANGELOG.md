# Catatan Rilis — Kantong Momo

Semua perubahan penting pada **Kantong Momo** dicatat di berkas ini mengikuti standar [Semantic Versioning](https://semver.org/).

## [1.0.0] — 2026-12-01 (Rilis Perdana)

### Antarmuka & Pengalaman Pengguna
- **Desain Bersih Minimalis (Light Default + Dark Mode):** Kanvas `#F4F4F5`, kartu flat `#FFFFFF` dengan hairline border `#E4E4E7`, tipografi lokal **Plus Jakarta Sans**, aksen Teal `#00A19A` & Crimson `#E30A16`, serta mode gelap `#0F0F12`.
- **Navigasi Bawah Flat Edge-to-Edge:** Bilah navigasi 5 tab (*Beranda*, *Layanan*, *Web*, *File*, *AI*) tanpa kapsul melayang dengan ikon stroke monokrom tipis, serta Aksi Cepat & Pengaturan di header kanan atas.
- **Splash Screen Kinetik 60 FPS:** Animasi *trim-path* vektor murni (`KineticSplashCanvas`) menggambar logo `KM` dari crimson ke teal disertai *double radar pulse* dan wordmark multi-warna `Kantong Momo` tanpa gambar statis.
- **Maskot Momo & Widget Native Android:** Aset maskot Momo untuk ikon launcher, fokus layar utama, dan 3 widget *frosted-light* (*Momo Status*, *Momo Aksi Cepat*, *Teman Momo*) plus Android Quick Settings Tile.

### Manajemen Server, VPS & Proxmox
- **Multi-Server & Dashboard Live:** Mendukung profil server LAN lokal, Tailscale (`100.x.x.x`), dan IP publik; pemantauan CPU, RAM, disk, load average, uptime, grafik kesehatan, **Backup Kustom** per server, serta reboot terkonfirmasi.
- **Layanan & Web Apps:** Kontrol unit `systemd` (termasuk daemon Proxmox VE) dan pratinjau aplikasi web internal via SSH tunnel.
- **File Server SFTP & Archive:** Berbasis `$HOME` (ramah non-root), pencarian file, antrean upload/download dengan jeda & lanjutkan, editor teks dengan deteksi konflik, kompresi/ekstraksi arsip, dan trash per user (`~/.kantongmomo_trash`).
- **Server Tools & Terminal:** Docker Manager (termasuk editor `docker-compose.yml` & jelajah file container), Log Viewer (`journalctl`), Process Manager dengan proteksi PID kritis, VPS Doctor (skor 0–100), Audit Keamanan, SSL & Domain Monitor, serta terminal SSH multi-tab (`xterm.js` + `tmux`).

### Asisten AI 9router & Morphing `PromptInput`
- **Integrasi Native 9router (OpenAI-Compatible):** Konfigurasi Base URL & API Key terenkripsi di Android Keystore, pemuatan daftar model otomatis dari `GET /models`, streaming SSE, kontrol `reasoning_effort` (`Low`/`Medium`/`Max Effort`), lampiran gambar (*vision*) & file teks, serta switch opsional ke OpenCode SSH.
- **Morphing `PromptInput` & Eksekusi Terkonfirmasi:** Kolom input dengan animasi spring halus, attachment tray + pratinjau layar penuh, serta eksekusi blok perintah `bash` ke SSH melalui dialog konfirmasi dan pencatatan Audit Log lokal.

### Keamanan & Privasi
- Penyimpanan kredensial SSH & API Key 9router di **Android Keystore** (`encryptedSharedPreferences`, `android:allowBackup="false"`).
- **SSH Host-Key Pinning (TOFU)** termasuk pada proses *auto-reconnect*.
- **Kunci PIN** (`PBKDF2-HMAC-SHA256` + salt acak 16-byte `Random.secure()`) & **Ekspor Konfigurasi Terenkripsi** (`AES-256-GCM`).
- Nol tracking SDK, nol iklan, nol trafik keluar saat startup.
