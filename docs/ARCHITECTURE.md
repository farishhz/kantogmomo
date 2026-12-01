# Arsitektur Sistem — Kantong Momo

**Kantong Momo** (`id.apps.kantongmomo`) adalah klien manajemen server Android berbasis **Flutter** dan **Kotlin native** yang beroperasi penuh di perangkat pengguna tanpa backend perantara.

---

## Diagram Lapisan Sistem

```mermaid
flowchart TD
    UI["Lapisan Presentasi (Flutter 60 FPS)\nKineticSplash · Flat Nav · Dashboard · AI PromptInput · SFTP · Ops"]
    STATE["Manajemen State (Provider + Selector)\nAppState · Lazy-Mount MainShell"]
    SSH["Mesin SSH & SFTP\nSshService (dartssh2) · RemoteFileService ($HOME) · ServerProbe"]
    AI["Mesin AI Dual-Mode\nNineRouterApi (HTTP/SSE) · OpenCodeApi (SSH CLI)"]
    SEC["Keamanan & Penyimpanan Lokal\nAppStore (Android Keystore) · PinService (PBKDF2) · ConfigTransfer (AES-256-GCM)"]
    NATIVE["Jembatan Android Native (Kotlin)\nMainActivity · KantongMomoWidget (3 Widget) · Quick Settings Tile · Foreground Service"]

    UI --> STATE
    STATE --> SSH
    STATE --> AI
    STATE --> SEC
    STATE --> NATIVE
    SSH -->|"SSH / SFTP / Tunnel"| SERVER["Server Linux / VPS / Proxmox\n(LAN · Tailscale · Publik)"]
    AI -->|"HTTPS / SSE"| ROUTER["Endpoint 9router\n(OpenAI-Compatible)"]
```

---

## Struktur Modul Utama

### 1. Inti Antarmuka (`app/lib/core/` & `app/lib/widgets/`)
| Berkas | Tanggung Jawab |
| :--- | :--- |
| `core/theme.dart` | Sistem desain bersih bergaya TransGood (Light default `#F4F4F5`/`#FFFFFF`, Dark `#0F0F12`, tipografi lokal `Plus Jakarta Sans`, aksen Teal `#00A19A` & Crimson `#E30A16`). |
| `core/widgets.dart` | Primitif antarmuka minimalis (`SoftCard` flat 1px border, `PageHeader`, `IconBadge` monokrom, `StatusPill` titik 6px, `MeterBar`). |
| `core/app_dock.dart` | Bilah navigasi bawah flat edge-to-edge 5 tab dan *bottom sheet* Aksi Cepat. |
| `widgets/kinetic_splash.dart` | *Splash screen* 60 FPS berbasis `CustomPainter` + `PathMetric.extractPath` (logo `KM` *trim-path* + *double radar pulse* + wordmark multi-warna). |
| `widgets/prompt_input.dart` | Komponen input AI *morphing* dengan fisika spring, attachment tray + pratinjau penuh, pemilih model dinamis, dan pengatur effort 3-bar. |

### 2. Manajemen State & Persistensi (`app/lib/state/` & `app/lib/data/`)
- **`AppState` (`state/app_state.dart`):** Mengelola koneksi SSH aktif, metrik live, preferensi tema/bahasa, jadwal monitoring, dan konfigurasi 9router. `AppView` memakai `Selector` terisolasi agar pembaruan metrik tidak me-rebuild seluruh `MaterialApp`.
- **`MainShell` (`main.dart`):** Menggunakan *lazy-mount* pada 5 tab utama sehingga tab File, Layanan, Web, dan AI tidak menembak perintah SSH bersamaan saat Beranda dibuka.
- **`AppStore` (`data/store.dart`):** Memisahkan data sensitif (profil SSH, kunci privat, API Key 9router di `FlutterSecureStorage` / Android Keystore) dari preferensi ringan (`SharedPreferences`).

### 3. Layanan Jaringan & Operasional (`app/lib/services/`)
- **`SshService` & `ServerProbe`:** Koneksi SSH via `dartssh2`, verifikasi host-key TOFU, pengumpulan metrik CPU/RAM/disk/uptime, dan *local port forwarding* untuk preview Web Apps.
- **`RemoteFileService`:** Operasi SFTP berbasis `$HOME` (ramah user non-root), quoting argumen shell aman, antrean transfer, dan manajemen arsip/trash (`~/.kantongmomo_trash`).
- **`NineRouterApi` & `OpenCodeApi`:** Klien HTTP/SSE murni (`dart:io`, nol dependensi eksternal) untuk `GET /models` dan streaming `POST /chat/completions` 9router, beserta fallback ke CLI OpenCode via SSH.
- **`PinService`, `KeyService`, `ConfigTransfer`, `AuditService`:** Manajemen kunci Ed25519, PIN lock `PBKDF2-HMAC-SHA256`, ekspor/impor `AES-256-GCM`, dan catatan audit lokal.

### 4. Komponen Android Native (`app/android/app/src/main/kotlin/id/apps/kantongmomo/`)
- **`MainActivity.kt`:** `MethodChannel` (`id.apps.kantongmomo/platform`) untuk sinkronisasi metrik ke widget, deep-link dari widget, dan akses warna aksen sistem.
- **`KantongMomoWidget.kt`:** 3 widget layar utama *frosted-light* (*Momo Status*, *Momo Aksi Cepat*, *Teman Momo*).
- **`KantongMomoTileService.kt` & `KantongMomoService.kt`:** Quick Settings Tile Android dan layanan pemantauan latar belakang opsional.
