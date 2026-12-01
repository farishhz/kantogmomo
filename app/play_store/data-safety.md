# Keamanan Data — Kantong Momo

Ringkasan deklarasi privasi untuk **Kantong Momo** (`id.apps.kantongmomo`):

| Kategori | Status | Keterangan |
| :--- | :--- | :--- |
| Pengumpulan data ke server pengembang | **Tidak ada** | Aplikasi beroperasi 100% lokal tanpa backend pihak ketiga. |
| Pembagian data ke pihak ketiga | **Tidak ada** | Zero analytics, zero ad SDK, zero crash telemetry. |
| Enkripsi kredensial di perangkat | **Aktif** | Android Keystore (`FlutterSecureStorage`) + `allowBackup="false"`. |
| Enkripsi saat transit | **Aktif** | SSH/SFTP terenkripsi (`dartssh2`) & HTTPS untuk endpoint 9router pilihan Anda. |
| Pembuatan akun | **Tidak diperlukan** | Langsung digunakan tanpa registrasi atau langganan. |
