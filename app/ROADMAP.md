# Peta Jalan Fitur — Kantong Momo

Daftar rencana pengembangan **Kantong Momo** setelah rilis perdana **v1.0.0**.

---

## Sudah Tersedia di v1.0.0

- [x] Antarmuka bersih minimalis bergaya TransGood (Light default + Dark `#0F0F12`, tipografi lokal `Plus Jakarta Sans`, navigasi flat tanpa kapsul).
- [x] Splash screen animasi vektor *trim-path* 60 FPS (`KineticSplashCanvas`) anti-stuck.
- [x] Asisten AI 9router (Base URL + API Key Keystore, `GET /models` dinamis, streaming SSE, `reasoning_effort`, lampiran gambar/file) + morphing `PromptInput` & switch OpenCode SSH.
- [x] Multi-server LAN, Tailscale, dan Publik + Backup Kustom per server.
- [x] File Manager SFTP ramah non-root (`$HOME`), Docker Manager, Log Viewer, Process Manager, VPS Doctor, Audit Keamanan, SSL Monitor, Terminal SSH + `tmux`.
- [x] 3 Widget Android *frosted-light* Momo + Quick Settings Tile.

---

## Rencana Berikutnya

### v1.1 — Pengalaman Proxmox & AI Lebih Dalam
- [ ] Panel khusus **Proxmox VE** (daftar VM/LXC cepat: start, stop, shutdown, snapshot via `qm`/`pct` tanpa perlu REST token terpisah).
- [ ] Multi-preset endpoint AI (simpan beberapa profil 9router / OpenRouter / Ollama lokal dan beralih langsung dari `PromptInput`).
- [ ] Dukungan kunci SSH `RSA` / `ECDSA` impor langsung dari file `.pem` / OpenSSH.

### v1.2 — Otomasi & Produktivitas
- [ ] Snippet perintah cepat per grup server (mis. `docker compose pull && up -d`, `pveversion -v`).
- [ ] Widget interaktif dengan tombol *quick refresh* dan metrik jaringan (RX/TX).
- [ ] Mode *Split Terminal* pada layar tablet & perangkat lipat.
