# Kebijakan Privasi — Kantong Momo

*Berlaku sejak rilis v1.0.0*

**Kantong Momo** (`id.apps.kantongmomo`) dibangun dengan prinsip **privasi mutlak di perangkat (*local-first*)**. Pengembang tidak mengoperasikan server backend, tidak mengumpulkan data pengguna, dan tidak menyertakan SDK pelacakan pihak ketiga.

---

## 1. Data yang Tidak Pernah Dikumpulkan

Kantong Momo **tidak** mengumpulkan, mengirim, atau menjual:
- Data analitik penggunaan, crash log jarak jauh, atau *device fingerprint*.
- Kredensial SSH, kunci privat, alamat IP server, atau isi file SFTP Anda.
- Riwayat percakapan AI atau API Key 9router Anda ke pihak pengembang.

---

## 2. Penyimpanan Data di Perangkat Anda

Seluruh data tersimpan **100% secara lokal** pada perangkat Android Anda:
- **Android Keystore (`FlutterSecureStorage`):** Profil SSH, password, kunci privat Ed25519, hash PIN (`PBKDF2-HMAC-SHA256`), dan konfigurasi API Key 9router.
- **Penyimpanan Lokal (`SharedPreferences`):** Preferensi tampilan (tema, bahasa), daftar layanan/web app, riwayat metrik kesehatan, log audit lokal, dan riwayat sesi obrolan.
- **Cadangan Sistem Dinonaktifkan:** `android:allowBackup="false"` aktif di manifes Android agar kredensial tidak ikut terunggah otomatis ke cloud backup OS.

---

## 3. Koneksi Jaringan yang Dilakukan Aplikasi

Aplikasi hanya membuka koneksi jaringan atas tindakan eksplisit Anda ke tujuan yang Anda tentukan sendiri:
1. **Server SSH/SFTP Anda** (LAN, Tailscale, atau IP publik) untuk monitoring, terminal, manajemen layanan, dan transfer file.
2. **Endpoint AI 9router Anda** (opsional, hanya saat Anda mengisi Base URL & mengirim pesan / memuat model di tab AI).

Tidak ada *request* HTTP latar belakang saat startup, termasuk untuk font (seluruh font `Plus Jakarta Sans` dibundel lokal) maupun pengecekan pembaruan.

---

## 4. Izin Android yang Digunakan

| Izin | Tujuan |
| :--- | :--- |
| `INTERNET` & `ACCESS_NETWORK_STATE` | Menghubungkan langsung ke server SSH/SFTP dan endpoint 9router pilihan Anda. |
| `POST_NOTIFICATIONS` | Menampilkan peringatan lokal saat layanan berhenti atau CPU/RAM/disk melewati ambang batas. |
| `FOREGROUND_SERVICE` | Menjaga sesi pemantauan latar belakang dan pembaruan widget tetap berjalan bila diaktifkan. |
| Akses File (saat dipilih) | Hanya membaca/menyimpan file yang Anda pilih sendiri melalui pemilih sistem Android untuk SFTP, lampiran AI, atau ekspor konfigurasi `.enc`. |

---

## 5. Penghapusan Data

Anda dapat menghapus seluruh data kapan saja dengan memutus/menghapus profil di aplikasi, menghapus data aplikasi melalui Setelan Android, atau mencopot pemasangan aplikasi.
