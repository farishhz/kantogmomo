# Kebijakan Privasi Ringkas — Kantong Momo

**Kantong Momo** (`id.apps.kantongmomo`) adalah klien manajemen server Linux, VPS, dan Proxmox yang berjalan sepenuhnya di perangkat Android Anda.

- **Tanpa Pengumpulan Data:** Pengembang tidak mengumpulkan data pribadi, metrik penggunaan, kredensial SSH, maupun kunci API Anda.
- **Penyimpanan Terenkripsi Lokal:** Profil SSH, kunci privat Ed25519, PIN (`PBKDF2-HMAC-SHA256`), dan API Key 9router disimpan secara lokal di Android Keystore (`android:allowBackup="false"`).
- **Koneksi Langsung Pilihan Anda:** Aplikasi hanya menghubungi alamat server SSH/SFTP dan endpoint 9router yang Anda masukkan sendiri.

Lihat kebijakan lengkap pada berkas [docs/PRIVACY.md](../../docs/PRIVACY.md).
