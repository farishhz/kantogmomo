import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../services/platform_service.dart';
import '../services/update_service.dart';
import '../widgets/update_dialog.dart';

class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key});

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  String _version = '1.0.0';
  int _build = 2;
  bool _checkingUpdate = false;
  String? _updateStatus;
  AppUpdateInfo? _latestInfo;

  @override
  void initState() {
    super.initState();
    _loadVersion();
  }

  Future<void> _loadVersion() async {
    final info = await PlatformService.appVersion();
    if (!mounted) return;
    setState(() {
      _version = info.version;
      _build = info.build;
    });
  }

  Future<void> _checkUpdate() async {
    if (_checkingUpdate) return;
    if (_latestInfo != null && _latestInfo!.hasUpdate) {
      await showUpdateDialog(context, _latestInfo!);
      return;
    }
    setState(() {
      _checkingUpdate = true;
      _updateStatus = 'Memeriksa rilis terbaru…';
    });
    try {
      final info = await UpdateService.instance.checkForUpdate();
      if (!mounted) return;
      setState(() {
        _checkingUpdate = false;
        _latestInfo = info;
        _updateStatus = info.hasUpdate
            ? 'Versi v${info.latestVersion} tersedia — ketuk untuk perbarui'
            : 'Sudah versi terbaru (v${info.currentVersion})';
      });
      if (info.hasUpdate && mounted) {
        await showUpdateDialog(context, info);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _checkingUpdate = false;
        _updateStatus = 'Gagal memeriksa pembaruan. Coba lagi nanti.';
      });
    }
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final hasUpdate = _latestInfo?.hasUpdate ?? false;

    return Scaffold(
      appBar: AppBar(title: Text(L10n.t('about.title'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 36),
        children: [
          // Identitas aplikasi
          SoftCard(
            padding: const EdgeInsets.all(20),
            radius: 16,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.asset(
                        'assets/icon/momo.png',
                        width: 56,
                        height: 56,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Kantong Momo',
                            style: context.theme.textTheme.titleLarge?.copyWith(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.4,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'v$_version (build $_build) · oleh farishhz',
                            style: context.theme.textTheme.bodySmall?.copyWith(
                              color: context.textSoft,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  'Kelola server Linux, VPS, dan node Proxmox VE langsung dari ponsel — '
                  'monitoring live, layanan, Docker, SFTP, terminal SSH, dan asisten AI 9router.',
                  style: context.theme.textTheme.bodySmall?.copyWith(
                    color: context.textSoft,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // Informasi developer & pembaruan langsung
          _AboutSectionLabel('PENGEMBANG & PEMBARUAN'),
          const SizedBox(height: 8),
          SoftCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _AboutRow(
                  icon: Icons.person_outline_rounded,
                  title: 'Developer',
                  subtitle: 'farishhz',
                  trailing: Text(
                    'GitHub',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: context.textSoft,
                    ),
                  ),
                  onTap: () => _openUrl('https://github.com/farishhz'),
                ),
                Divider(height: 1, indent: 48, color: context.border),
                _AboutRow(
                  icon: Icons.code_rounded,
                  title: 'Repositori',
                  subtitle: 'farishhz/kantogmomo',
                  onTap: () =>
                      _openUrl('https://github.com/farishhz/kantogmomo'),
                ),
                Divider(height: 1, indent: 48, color: context.border),
                _AboutRow(
                  icon: Icons.system_update_outlined,
                  title: 'Cek Pembaruan',
                  subtitle: _updateStatus ??
                      'Periksa & pasang versi terbaru langsung dari aplikasi',
                  subtitleColor: hasUpdate ? Palette.teal : null,
                  trailing: _checkingUpdate
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : hasUpdate
                          ? const Text(
                              'Update',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Palette.teal,
                              ),
                            )
                          : null,
                  onTap: _checkUpdate,
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // Prinsip privasi & arsitektur
          _AboutSectionLabel('PRIVASI & ARSITEKTUR'),
          const SizedBox(height: 8),
          SoftCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _AboutInfoRow(
                  icon: Icons.verified_user_outlined,
                  title: '100% Lokal & Privat',
                  subtitle:
                      'Tanpa tracking SDK, tanpa iklan, tanpa server perantara. '
                      'Kredensial SSH & PIN tersimpan terenkripsi di Android Keystore.',
                ),
                Divider(height: 1, indent: 48, color: context.border),
                _AboutInfoRow(
                  icon: Icons.dns_outlined,
                  title: 'LAN, Tailscale & VPS Publik',
                  subtitle:
                      'Mendukung multi-server, Proxmox VE, host-key pinning (TOFU), '
                      'kunci Ed25519, dan pembaruan APK tanpa menghapus data.',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AboutSectionLabel extends StatelessWidget {
  const _AboutSectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 2),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.7,
          color: context.textSoft,
        ),
      ),
    );
  }
}

class _AboutRow extends StatelessWidget {
  const _AboutRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailing,
    this.subtitleColor,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Widget? trailing;
  final Color? subtitleColor;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Icon(icon, size: 19, color: context.text),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: context.theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.theme.textTheme.bodySmall?.copyWith(
                      color: subtitleColor ?? context.textSoft,
                    ),
                  ),
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 8),
              trailing!,
            ],
            const SizedBox(width: 4),
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: context.textSoft,
            ),
          ],
        ),
      ),
    );
  }
}

class _AboutInfoRow extends StatelessWidget {
  const _AboutInfoRow({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 19, color: context.text),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: context.theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: context.theme.textTheme.bodySmall?.copyWith(
                    color: context.textSoft,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
