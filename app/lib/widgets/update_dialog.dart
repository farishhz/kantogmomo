import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/theme.dart';
import '../services/platform_service.dart';
import '../services/update_service.dart';

/// Cek pembaruan secara senyap 1x per sesi aplikasi.
/// Jika ada versi lebih baru di GitHub Releases, otomatis tampilkan kartu popup elegan.
Future<void> checkAutoUpdateSilently(BuildContext context) async {
  final svc = UpdateService.instance;
  if (svc.hasAutoChecked) return;
  svc.markAutoChecked();

  await Future<void>.delayed(const Duration(milliseconds: 1200));
  if (!context.mounted) return;

  try {
    final info = await svc.checkForUpdate();
    if (!context.mounted) return;
    if (!info.hasUpdate || svc.isDismissed(info.latestVersion)) return;
    await showUpdateDialog(context, info);
  } catch (_) {
    // Senyap jika offline / rate-limit GitHub agar tidak mengganggu pemakaian lokal.
  }
}

/// Tampilkan popup card pembaruan bergaya bersih minimalis (tanpa kapsul / AI slop).
Future<void> showUpdateDialog(BuildContext context, AppUpdateInfo info) {
  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (_) => _UpdatePopupCard(info: info),
  );
}

class _UpdatePopupCard extends StatefulWidget {
  const _UpdatePopupCard({required this.info});

  final AppUpdateInfo info;

  @override
  State<_UpdatePopupCard> createState() => _UpdatePopupCardState();
}

class _UpdatePopupCardState extends State<_UpdatePopupCard> {
  bool _downloading = false;
  bool _cancelled = false;
  int _received = 0;
  int _total = 0;
  String? _downloadedPath;
  String? _statusNote;
  String? _errorText;

  double? get _progress {
    final total = _total > 0 ? _total : widget.info.apkSizeBytes;
    if (total <= 0) return null;
    return (_received / total).clamp(0.0, 1.0);
  }

  String _mb(int bytes) => '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';

  Future<void> _startUpdate() async {
    if (_downloadedPath != null) {
      await _triggerInstall(_downloadedPath!);
      return;
    }

    final apkUrl = widget.info.apkUrl;
    if (apkUrl == null || apkUrl.isEmpty) {
      final uri = Uri.tryParse(widget.info.releaseUrl);
      if (uri != null) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
      return;
    }

    setState(() {
      _downloading = true;
      _cancelled = false;
      _received = 0;
      _total = widget.info.apkSizeBytes;
      _errorText = null;
      _statusNote = null;
    });

    try {
      final path = await UpdateService.instance.downloadApk(
        apkUrl,
        onProgress: (rec, tot) {
          if (!mounted) return;
          setState(() {
            _received = rec;
            if (tot > 0) _total = tot;
          });
        },
        isCancelled: () => _cancelled,
      );
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _downloadedPath = path;
      });
      await _triggerInstall(path);
    } catch (e) {
      if (!mounted) return;
      if (isUpdateDownloadCancelled(e)) {
        setState(() {
          _downloading = false;
          _statusNote = 'Unduhan dibatalkan.';
        });
        return;
      }
      setState(() {
        _downloading = false;
        _errorText = 'Gagal mengunduh pembaruan. Periksa koneksi internet.';
      });
    }
  }

  Future<void> _triggerInstall(String path) async {
    final res = await PlatformService.installApk(path);
    if (!mounted) return;
    switch (res) {
      case 'started':
        setState(() {
          _statusNote =
              'Installer Android dibuka. Pilih Update untuk memasang tanpa menghapus data.';
          _errorText = null;
        });
      case 'permission_required':
        setState(() {
          _statusNote =
              'Aktifkan izin "Install aplikasi tidak dikenal" untuk Kantong Momo, lalu ketuk Pasang Sekarang.';
          _errorText = null;
        });
      default:
        setState(() {
          _errorText =
              'Tidak dapat membuka installer otomatis. Coba unduh ulang atau buka halaman rilis.';
        });
    }
  }

  void _dismiss() {
    if (_downloading) {
      setState(() => _cancelled = true);
      return;
    }
    UpdateService.instance.dismissVersion(widget.info.latestVersion);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final info = widget.info;
    final versionLine = [
      'v${info.currentVersion} → v${info.latestVersion}',
      if (info.formattedSize.isNotEmpty) info.formattedSize,
    ].join('  ·  ');

    final progress = _progress;
    final pctText = progress != null ? '${(progress * 100).round()}%' : '';
    final totalBytes = _total > 0 ? _total : info.apkSizeBytes;

    return PopScope(
      canPop: !_downloading,
      child: Dialog(
        backgroundColor: context.surface,
        elevation: 0,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: context.border, width: 1),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Eyebrow brand minimal tanpa kapsul
              Row(
                children: [
                  const Icon(Icons.circle, size: 7, color: Palette.crimson),
                  const SizedBox(width: 4),
                  const Icon(Icons.circle, size: 7, color: Palette.teal),
                  const SizedBox(width: 8),
                  Text(
                    'PEMBARUAN KANTONG MOMO',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.7,
                      color: context.textSoft,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Versi baru tersedia',
                style: context.theme.textTheme.titleLarge?.copyWith(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                versionLine,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: context.textSoft,
                ),
              ),
              const SizedBox(height: 14),

              // Ringkasan pembaruan dalam bingkai hairline halus
              Container(
                constraints: const BoxConstraints(maxHeight: 150),
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: context.isDark
                      ? Palette.surfaceDarkAlt
                      : const Color(0xFFF4F4F5),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: context.border),
                ),
                child: SingleChildScrollView(
                  child: Text(
                    info.notes,
                    style: context.theme.textTheme.bodySmall?.copyWith(
                      color: context.text,
                      height: 1.5,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ),

              if (_downloading) ...[
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 4,
                    backgroundColor: context.border,
                    color: Palette.teal,
                  ),
                ),
                const SizedBox(height: 7),
                Row(
                  children: [
                    Text(
                      'Mengunduh APK… $pctText',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: context.text,
                      ),
                    ),
                    const Spacer(),
                    if (totalBytes > 0)
                      Text(
                        '${_mb(_received)} / ${_mb(totalBytes)}',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: context.textSoft,
                        ),
                      ),
                  ],
                ),
              ],

              if (_statusNote != null) ...[
                const SizedBox(height: 12),
                Text(
                  _statusNote!,
                  style: TextStyle(
                    fontSize: 12,
                    color: Palette.teal,
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                  ),
                ),
              ],

              if (_errorText != null) ...[
                const SizedBox(height: 12),
                Text(
                  _errorText!,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Palette.crimson,
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                  ),
                ),
              ],

              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 44,
                      child: OutlinedButton(
                        onPressed: _dismiss,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: context.text,
                          side: BorderSide(color: context.border),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(11),
                          ),
                        ),
                        child: Text(_downloading ? 'Batal' : 'Nanti'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: SizedBox(
                      height: 44,
                      child: FilledButton(
                        onPressed: _downloading ? null : _startUpdate,
                        style: FilledButton.styleFrom(
                          backgroundColor:
                              context.isDark ? Colors.white : Palette.ink,
                          foregroundColor:
                              context.isDark ? Palette.ink : Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(11),
                          ),
                        ),
                        child: Text(
                          _downloadedPath != null
                              ? 'Pasang Sekarang'
                              : (info.apkUrl != null
                                  ? 'Perbarui Sekarang'
                                  : 'Buka Rilis'),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
