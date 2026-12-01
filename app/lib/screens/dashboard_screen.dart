import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/backup_action.dart';
import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/models.dart';
import '../state/app_state.dart';
import '../widgets/momo_banner.dart';
import 'snippets_sheet.dart';

/// Beranda Workspace Kantong Momo:
/// - Server Switcher instan di header kiri atas (pindah LAN / Tailscale / VPS 1-ketuk).
/// - Banner 3D plush Momo Server (`banner-server.webp`).
/// - Strip Telemetri 3-kolom ringkas (CPU · RAM · Disk + Uptime/Load), berbeda dari grid 2×2 lama.
/// - Pintasan Brankas Snippet, Backup Kustom, Proxmox VE, Server Tools, & Layanan aktif.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  ServerMetrics? _metrics;
  Map<String, String> _statuses = {};
  bool _loading = true;
  bool _switching = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool retried = false}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final state = context.read<AppState>();
    try {
      final metrics = await state.probe.metrics();
      final statuses = await state.probe.serviceStatuses(state.services);
      await state.recordHealth(metrics);
      await state.refreshWidget(metrics: metrics);
      if (!mounted) return;
      setState(() {
        _metrics = metrics;
        _statuses = statuses;
        _loading = false;
      });
    } catch (e) {
      if (!retried) {
        final reconnected = await state.reconnect();
        if (reconnected && mounted) {
          await _load(retried: true);
          return;
        }
      }
      if (!mounted) return;
      setState(() {
        _error = 'Gagal mengambil data: $e';
        _loading = false;
      });
    }
  }

  Future<void> _openServerSwitcher() async {
    final state = context.read<AppState>();
    final profiles = await state.store.loadProfiles();
    if (!mounted) return;
    final current = state.profile;

    final chosen = await showModalBottomSheet<ServerProfile>(
      context: context,
      backgroundColor: context.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Pindah Server',
                      style: ctx.theme.textTheme.titleMedium,
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      Navigator.of(context).pushNamed('/connect');
                    },
                    child: const Text('Kelola Host'),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              if (profiles.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  child: Text(
                    'Belum ada profil server lain.',
                    style: ctx.theme.textTheme.bodySmall,
                  ),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 340),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: profiles.length,
                    separatorBuilder: (_, __) =>
                        Divider(height: 1, color: ctx.border),
                    itemBuilder: (_, i) {
                      final p = profiles[i];
                      final isCur = current != null &&
                          current.host == p.host &&
                          current.port == p.port;
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          Icons.dns_outlined,
                          size: 19,
                          color: isCur ? Palette.teal : ctx.textSoft,
                        ),
                        title: Text(
                          p.name,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight:
                                isCur ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                        subtitle: Text(
                          '${p.username}@${p.host} · ${p.group}',
                          style: ctx.theme.textTheme.bodySmall,
                        ),
                        trailing: isCur
                            ? const Icon(Icons.check_rounded,
                                size: 18, color: Palette.teal)
                            : null,
                        onTap: () => Navigator.pop(ctx, p),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    if (chosen == null || !mounted) return;
    if (current != null &&
        chosen.host == current.host &&
        chosen.port == current.port) {
      return;
    }

    setState(() => _switching = true);
    try {
      await state.connect(chosen, verifyHost: (_, __) async => false);
      if (!mounted) return;
      setState(() => _switching = false);
      await _load();
    } catch (_) {
      if (!mounted) return;
      setState(() => _switching = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            state.lastError ?? 'Gagal berpindah ke ${chosen.name}.',
          ),
        ),
      );
    }
  }

  Future<void> _backup() => runBackupDialog(context);

  Future<void> _reboot() async {
    HapticFeedback.heavyImpact();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(L10n.t('dash.restartTitle')),
        content: Text(L10n.t('dash.restartBody')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(L10n.t('common.cancel')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Palette.crimson),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(L10n.t('dash.restartConfirm')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final state = context.read<AppState>();
    try {
      await state.ssh.run('reboot');
    } catch (_) {}
    if (!mounted) return;
    state.disconnect();
    Navigator.of(context).pushReplacementNamed('/connect');
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final metrics = _metrics ?? const ServerMetrics();
    final hostLabel = state.profile?.name ?? metrics.hostname;

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () => _load(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
          children: [
            // Header Workspace dengan Server Switcher instan
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _switching ? null : _openServerSwitcher,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                hostLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.theme.textTheme.titleLarge
                                    ?.copyWith(letterSpacing: -0.4),
                              ),
                            ),
                            const SizedBox(width: 4),
                            if (_switching)
                              const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(strokeWidth: 1.8),
                              )
                            else
                              Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 19,
                                color: context.textSoft,
                              ),
                          ],
                        ),
                        const SizedBox(height: 1),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: state.isConnected
                                    ? Palette.teal
                                    : Palette.crimson,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '${state.profile?.username ?? 'user'}@${state.profile?.address ?? '—'}',
                              style: context.theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Brankas Snippet',
                  onPressed: () => showSnippetsSheet(context),
                  icon: Icon(Icons.code_rounded, size: 20, color: context.text),
                ),
                IconButton(
                  tooltip: state.dark
                      ? L10n.t('dash.lightMode')
                      : L10n.t('dash.darkMode'),
                  onPressed: () => state.setDark(!state.dark),
                  icon: Icon(
                    state.dark
                        ? Icons.light_mode_outlined
                        : Icons.dark_mode_outlined,
                    size: 20,
                    color: context.text,
                  ),
                ),
                IconButton(
                  tooltip: L10n.t('settings.title'),
                  onPressed: () => Navigator.of(context).pushNamed('/settings'),
                  icon: Icon(Icons.settings_outlined,
                      size: 20, color: context.text),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Banner 3D plush Momo Server (TransGood Kartu style)
            MomoFeatureBanner(
              assetPath: 'assets/momo/banner-server.webp',
              eyebrow: _loading
                  ? 'Menyinkronkan metrik…'
                  : '${L10n.t('common.connected')} · ${metrics.uptime}',
              eyebrowDotColor: _loading ? Palette.amber : Palette.teal,
              title: metrics.hostname,
              subtitle: '${metrics.ip} · ${metrics.os}',
              height: 132,
            ),

            if (_error != null) ...[
              const SizedBox(height: 12),
              SoftCard(
                borderColor: Palette.crimson.withValues(alpha: 0.35),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline_rounded,
                        size: 18, color: Palette.crimson),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(_error!, style: const TextStyle(fontSize: 12.5)),
                    ),
                    IconButton(
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      onPressed: _load,
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 16),

            // Strip Telemetri 3-Kolom Terpadu (orisinal Kantong Momo)
            SoftCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
                    child: IntrinsicHeight(
                      child: Row(
                        children: [
                          Expanded(
                            child: _TelemetryCol(
                              label: 'CPU',
                              value: _loading
                                  ? '…'
                                  : '${metrics.cpuPercent.toStringAsFixed(0)}%',
                              percent: metrics.cpuPercent,
                              color: Palette.teal,
                            ),
                          ),
                          VerticalDivider(width: 22, color: context.border),
                          Expanded(
                            child: _TelemetryCol(
                              label: 'RAM',
                              value: _loading
                                  ? '…'
                                  : '${metrics.memPercent.toStringAsFixed(0)}%',
                              percent: metrics.memPercent,
                              color: Palette.transitBlue,
                            ),
                          ),
                          VerticalDivider(width: 22, color: context.border),
                          Expanded(
                            child: _TelemetryCol(
                              label: 'Disk',
                              value: _loading
                                  ? '…'
                                  : '${metrics.diskPercent.toStringAsFixed(0)}%',
                              percent: metrics.diskPercent,
                              color: context.text,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Divider(height: 1, color: context.border),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 9, 8, 9),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _loading
                                    ? 'Membaca sistem…'
                                    : 'Uptime ${metrics.uptime}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.theme.textTheme.bodySmall?.copyWith(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: context.text,
                                ),
                              ),
                              if (!_loading) ...[
                                const SizedBox(height: 2),
                                Text(
                                  'RAM ${metrics.memoryText} · Load ${metrics.load}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.theme.textTheme.bodySmall?.copyWith(
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        GestureDetector(
                          onTap: _load,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Icon(
                              Icons.refresh_rounded,
                              size: 16,
                              color: context.textSoft,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // Baris Aksi 3-Kolom Ringkas
            Row(
              children: [
                Expanded(
                  child: _CompactAction(
                    icon: Icons.code_rounded,
                    label: 'Snippet',
                    onTap: () => showSnippetsSheet(context),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _CompactAction(
                    icon: Icons.save_outlined,
                    label: 'Backup',
                    onTap: _backup,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _CompactAction(
                    icon: Icons.restart_alt_rounded,
                    label: 'Reboot',
                    danger: true,
                    onTap: _reboot,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 18),
            Padding(
              padding: const EdgeInsets.only(left: 2, bottom: 7),
              child: Text(
                'INFRASTRUKTUR & ALAT',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.7,
                  color: context.textSoft,
                ),
              ),
            ),
            SoftCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  _NavListRow(
                    icon: Icons.layers_outlined,
                    title: 'Proxmox VE (VM & LXC)',
                    subtitle: 'Start, shutdown, & reboot node Proxmox 1-ketuk',
                    onTap: () => Navigator.of(context).pushNamed('/proxmox'),
                  ),
                  Divider(height: 1, indent: 46, color: context.border),
                  _NavListRow(
                    icon: Icons.monitor_heart_outlined,
                    title: L10n.t('ops.title'),
                    subtitle: 'Log Viewer, Docker, Proses, VPS Doctor, SSL',
                    onTap: () => Navigator.of(context).pushNamed('/ops'),
                  ),
                  Divider(height: 1, indent: 46, color: context.border),
                  _NavListRow(
                    icon: Icons.dns_outlined,
                    title: L10n.t('dash.allServers'),
                    subtitle: L10n.t('dash.allServersSub'),
                    onTap: () => Navigator.of(context).pushNamed('/servers'),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 18),
            Padding(
              padding: const EdgeInsets.only(left: 2, bottom: 7),
              child: Text(
                'PULSE LAYANAN',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.7,
                  color: context.textSoft,
                ),
              ),
            ),
            SoftCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: Column(
                children: [
                  for (var i = 0; i < state.services.take(3).length; i++) ...[
                    if (i > 0) Divider(height: 1, color: context.border),
                    Builder(builder: (context) {
                      final service = state.services[i];
                      return ListTile(
                        dense: true,
                        contentPadding: const EdgeInsets.symmetric(vertical: 1),
                        leading: Icon(
                          iconFor(service.iconKey),
                          size: 18,
                          color: context.textSoft,
                        ),
                        title: Text(
                          service.name,
                          style: context.theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        trailing: _loading
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(strokeWidth: 1.8),
                              )
                            : StatusPill(_statuses[service.unit] ?? 'unknown'),
                      );
                    }),
                  ],
                  if (state.services.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(14),
                      child: Text('Belum ada layanan. Tambahkan di Pengaturan.'),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TelemetryCol extends StatelessWidget {
  const _TelemetryCol({
    required this.label,
    required this.value,
    required this.percent,
    required this.color,
  });

  final String label;
  final String value;
  final double percent;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: context.theme.textTheme.bodySmall?.copyWith(
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: context.theme.textTheme.titleLarge?.copyWith(
            fontSize: 19,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 8),
        MeterBar(percent, color),
      ],
    );
  }
}

class _CompactAction extends StatelessWidget {
  const _CompactAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final fg = danger ? Palette.crimson : context.text;
    return SoftCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 16, color: fg),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NavListRow extends StatelessWidget {
  const _NavListRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Icon(icon, size: 19, color: context.text),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: context.theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, size: 18, color: context.textSoft),
          ],
        ),
      ),
    );
  }
}
