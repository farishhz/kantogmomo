# Panduan Kontribusi — Kantong Momo

Terima kasih tertarik membantu mengembangkan **Kantong Momo**. Panduan singkat ini menjaga kualitas kode, performa 60 FPS, dan prinsip privasi tetap konsisten.

---

## Prinsip Utama Proyek

1. **100% Lokal & Privat:** Dilarang menambahkan SDK analitik, crash reporter eksternal, iklan, atau *network fetch* tersembunyi saat aplikasi dimulai.
2. **Desain Bersih Minimalis:** Ikuti palet di `app/lib/core/theme.dart` (`#F4F4F5` / `#FFFFFF` / `#18181B` / `#00A19A` / `#E30A16`), kartu flat hairline border, dan ikon stroke monokrom tipis tanpa kapsul berlebihan.
3. **Ramah Non-Root & Multi-Jaringan:** Jangan mengasumsikan direktori `/root` atau akses internet publik — seluruh fitur SSH/SFTP harus bekerja mulus pada user biasa di jaringan LAN maupun Tailscale.

---

## Alur Pengembangan Lokal

```bash
# 1. Fork & clone repositori
git clone https://github.com/farishhz/kantogmomo.git
cd kantogmomo/app

# 2. Pasang dependensi Flutter
flutter pub get

# 3. Pastikan bersih dari warning/error dan seluruh test lulus
flutter analyze --no-fatal-infos
flutter test
```

### Konvensi Commit

Gunakan format singkat dan deskriptif:
- `feat:` penambahan fitur baru
- `fix:` perbaikan bug atau regresi
- `ui:` penyempurnaan antarmuka dan animasi
- `docs:` pembaruan dokumentasi
- `chore:` pemeliharaan CI, konfigurasi build, atau dependensi

---

## Mengajukan Pull Request

- Pastikan PR fokus pada satu perubahan yang jelas.
- Sertakan tangkapan layar (*before/after*) bila mengubah komponen antarmuka.
- Verifikasi bahwa `flutter analyze --no-fatal-infos` dan `flutter test` lulus sebelum mengajukan PR.
