# Panduan Penggunaan — Kantong Momo

Panduan ringkas mulai dari koneksi perdana hingga konfigurasi **Proxmox**, **Tailscale**, dan **AI 9router**.

---

## 1. Menghubungkan Server Pertama

1. Buka **Kantong Momo** dan masukkan alamat host:
   - **Proxmox / Server LAN:** IP lokal seperti `192.168.1.20`
   - **Mesh Tailscale:** IP Tailscale `100.x.x.x` (pastikan aplikasi Tailscale aktif di Android)
   - **VPS Publik:** IP publik atau nama domain (mis. `vps.domainanda.id`)
2. Isi **Port** (`22` default), **Username** (`root` atau user non-root seperti `ubuntu` / `faris`), dan **Password** atau **SSH Key Ed25519**.
3. Pada koneksi pertama, verifikasi dan simpan sidik jari SSH (*Host-Key Pinning*).

> **Tips:** Gunakan **SSH Key Ed25519** bawaan dari menu **Pengaturan → SSH Key** agar login lebih cepat dan aman tanpa mengetik password berulang.

---

## 2. Navigasi & Aksi Cepat

- **Bilah Bawah (5 Tab):** Berpindah cepat antara **Beranda**, **Layanan**, **Web**, **File**, dan **AI**.
- **Header Kanan Atas (Beranda):**
  - Ikon **Terminal (`>_`)** membuka menu Aksi Cepat (Terminal SSH, Server Tools, Backup Kustom, Restart).
  - Ikon **Bulan/Matahari** beralih instan antara mode Terang (default) dan Gelap.
  - Ikon **Gear** membuka halaman **Pengaturan**.

---

## 3. Backup Kustom (Proxmox & Skrip Pribadi)

Tidak ada perintah backup yang di-hardcode. Pada kartu **Backup Kustom** di Beranda, Anda dapat menyimpan perintah khusus untuk tiap profil server — misalnya:
- Proxmox VE: `vzdump 100 --mode snapshot --compress zstd`
- Database/Skrip sendiri: `~/scripts/backup-db.sh`

---

## 4. Mengatur Asisten AI 9router

1. Buka tab **AI** → ketuk ikon **Pengaturan (`tune`)** di kanan atas (atau lewat **Pengaturan → AI & 9router**).
2. Pilih mode **9router API**.
3. Masukkan **Base URL** 9router Anda (contoh: `http://100.64.0.5:20128/v1` atau `https://router.domainanda.id/v1`) dan **API Key**.
4. Ketuk **Tes & Muat Model** untuk memverifikasi koneksi dan menarik daftar model dari `GET /models`, lalu ketuk **Simpan**.
5. Di kolom input bawah (`PromptInput`), Anda bisa langsung:
   - Mengganti model sesuai daftar dari 9router.
   - Mengubah level penalaran (`Low` → `Medium` → `Max Effort`).
   - Melampirkan gambar atau file teks lewat tombol **`+`**.
   - Menjalankan blok kode `bash` yang disarankan AI langsung ke SSH (dengan konfirmasi eksplisit).

---

## 5. Widget Layar Utama & Keamanan

- **Widget Momo:** Tekan lama layar utama Android → *Widget* → pilih **Momo Status**, **Momo Aksi Cepat**, atau **Teman Momo**.
- **Kunci PIN & Cadangan:** Aktifkan kunci PIN di **Pengaturan → Kunci PIN** dan gunakan **Ekspor Konfigurasi** (file `.enc` terenkripsi AES-256-GCM) saat berpindah perangkat.
