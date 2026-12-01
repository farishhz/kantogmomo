# Kebijakan Keamanan — Kantong Momo

Keamanan kredensial server dan kunci API adalah prioritas utama di **Kantong Momo**.

---

## Versi yang Didukung

| Versi | Status Dukungan |
| :--- | :--- |
| `1.0.x` | Didukung aktif |

---

## Lapisan Proteksi Bawaan

- **Enkripsi Kredensial di Perangkat:** Profil SSH, kata sandi, kunci privat Ed25519, dan API Key 9router disimpan menggunakan `FlutterSecureStorage` berbasis Android Keystore (`encryptedSharedPreferences: true`) dengan `android:allowBackup="false"`.
- **SSH Host-Key Pinning (TOFU):** Sidik jari host direkam pada koneksi perdana dan setiap perubahan sidik jari — termasuk saat *auto-reconnect* — otomatis membatalkan koneksi.
- **Kunci PIN & Cadangan Terenkripsi:** PIN diamankan dengan `PBKDF2-HMAC-SHA256` + salt acak 16-byte (`Random.secure()`). File ekspor konfigurasi dienkripsi `AES-256-GCM` dengan 150.000 iterasi PBKDF2.
- **Proteksi Aksi Destruktif:** Perintah reboot, stop/kill proses kritis (`sshd`, `systemd`, `dockerd`), dan eksekusi perintah shell dari Asisten AI selalu memerlukan konfirmasi eksplisit serta dicatat di Audit Log lokal.

---

## Melaporkan Kerentanan

Jika Anda menemukan celah keamanan (misalnya potensi kebocoran kredensial, injeksi shell pada SFTP/SSH, atau celah kriptografi):

1. **Jangan** membuka *issue* publik untuk kerentanan yang belum ditambal.
2. Laporkan melalui tab **Security → Advisories** pada repositori GitHub (`https://github.com/farishhz/kantogmomo/security/advisories`).
3. Sertakan langkah reproduksi singkat, versi aplikasi, dan perkiraan dampak agar perbaikan dapat segera dirilis.
