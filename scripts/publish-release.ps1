param(
    [string]$Version = "1.0.0",
    [string]$Repo = "farishhz/kantogmomo"
)

$ErrorActionPreference = "Stop"
$Tag = "v$Version"

Write-Host "==> Menunggu build GitHub Actions terbaru untuk $Repo..." -ForegroundColor Cyan
Start-Sleep -Seconds 3
$RunId = gh run list -R $Repo --limit 1 --json databaseId -q ".[0].databaseId"
if (-not $RunId) {
    throw "Tidak ada run GitHub Actions ditemukan di $Repo. Pastikan Anda sudah git push ke main."
}

Write-Host "==> Memantau CI run #$RunId..." -ForegroundColor Cyan
gh run watch $RunId -R $Repo --exit-status

$TmpDir = Join-Path $env:TEMP "kantongmomo_release_$Version"
if (Test-Path $TmpDir) { Remove-Item $TmpDir -Recurse -Force }
New-Item -ItemType Directory -Path $TmpDir | Out-Null

Write-Host "==> Mengunduh artifact APK dari run #$RunId..." -ForegroundColor Cyan
gh run download $RunId -R $Repo -n kantong-momo-apk -D $TmpDir

$ApkSrc = Join-Path $TmpDir "app-release.apk"
if (-not (Test-Path $ApkSrc)) {
    throw "Artifact app-release.apk tidak ditemukan di $TmpDir."
}

$ApkName = "Kantong-Momo-$Tag.apk"
$ApkOut = Join-Path (Resolve-Path "..") $ApkName
Copy-Item $ApkSrc $ApkOut -Force

$Bytes = (Get-Item $ApkOut).Length
$SizeMb = [math]::Round($Bytes / 1MB, 2)
$SizeFmt = $Bytes.ToString("N0")
$Sha256 = (Get-FileHash $ApkOut -Algorithm SHA256).Hash.ToUpper()

$ShaFile = Join-Path $TmpDir "$ApkName.sha256"
"$Sha256  $ApkName" | Set-Content -Path $ShaFile -Encoding ascii

$NotesFile = Join-Path $TmpDir "release-notes.md"
@"
## Kantong Momo $Tag (Android APK)

Rilis resmi **Kantong Momo** — pendamping manajemen server Linux, VPS, dan **Proxmox** (LAN, Tailscale, maupun Publik) langsung dari ponsel, 100% lokal, ringan 60 FPS, tanpa tracking, dan dilengkapi **AI 9router**.

### Yang Baru & Disempurnakan
- **Navigasi Flat Minimalis & Anti-Kapsul:** Bilah navigasi bawah flat edge-to-edge (`1px` border atas, 5 tab tanpa kapsul) dengan ikon stroke monokrom tipis, kartu flat `1px` border, dan Aksi Cepat/Pengaturan di header kanan atas.
- **Asisten AI 9router & Morphing ``PromptInput``:** Konfigurasi Base URL & API Key 9router terenkripsi di Android Keystore, pemuatan daftar model otomatis (`GET /models`), streaming SSE real-time, kontrol `reasoning_effort` (`Low`/`Medium`/`Max Effort`), lampiran gambar & file teks, serta switch opsional ke OpenCode SSH.
- **Splash Screen Kinetik 60 FPS:** Animasi vektor *trim-path* murni (`KineticSplashCanvas`) menggambar logo `KM` dari crimson (`#E30A16`) ke teal (`#00A19A`) disertai *double radar pulse* dan wordmark multi-warna `Kantong Momo`.
- **Aset Maskot Momo & Tipografi Lokal:** Aset maskot Momo asli, font lokal `Plus Jakarta Sans`, 3 widget layar utama *frosted-light*, File Server SFTP ramah non-root (`$HOME`), serta Backup Kustom per server.

### Verifikasi Berkas Rilis
- **Berkas:** ``$ApkName``
- **Ukuran:** $SizeMb MB ($SizeFmt bytes)
- **SHA-256:** ``$Sha256``
"@ | Set-Content -Path $NotesFile -Encoding utf8

Write-Host "==> Membuat & mendorong tag $Tag..." -ForegroundColor Cyan
git tag -f $Tag
git push origin $Tag --force

Write-Host "==> Menerbitkan GitHub Release $Tag di $Repo..." -ForegroundColor Cyan
gh release create $Tag $ApkOut $ShaFile `
    --repo $Repo `
    --title "Kantong Momo $Tag" `
    --notes-file $NotesFile `
    --latest

Remove-Item $TmpDir -Recurse -Force
Write-Host "`nSelesai! APK tersimpan di: $ApkOut" -ForegroundColor Green
