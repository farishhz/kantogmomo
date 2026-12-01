import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/models.dart';
import '../data/ops_models.dart';
import '../services/ops_service.dart';
import '../state/app_state.dart';
import '../widgets/momo_banner.dart';
import 'docker_screen.dart';
import 'doctor_screen.dart';
import 'logs_screen.dart';
import 'processes_screen.dart';
import 'security_screen.dart';
import 'ssl_monitor_screen.dart';
import 'transfers_screen.dart';
import 'audit_log_screen.dart';

class OpsScreen extends StatefulWidget {
  const OpsScreen({super.key});

  @override
  State<OpsScreen> createState() => _OpsScreenState();
}

class _OpsScreenState extends State<OpsScreen> {
  ServerMetrics? _metrics;
  bool _dockerAvailable = true;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final state = context.read<AppState>();
    try {
      final results = await Future.wait<Object?>([
        state.probe.metrics(),
        DockerService(state.ssh).overview(),
      ]);
      if (!mounted) return;
      setState(() {
        _metrics = results[0] as ServerMetrics?;
        _dockerAvailable = (results[1] as DockerOverview).available;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(
        title: Text(L10n.t('ops.title')),
        actions: [
          IconButton(
            tooltip: L10n.t('common.refresh'),
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 36),
          children: [
            MomoFeatureBanner(
              assetPath: 'assets/momo/banner-ops.webp',
              eyebrow: state.profile?.address ?? 'ssh',
              eyebrowDotColor: Palette.teal,
              title: L10n.t('ops.title'),
              subtitle: 'Log, Docker, proses, & keamanan dalam satu tempat.',
              height: 132,
            ),
            const SizedBox(height: 14),
            if (_loading) ...[
              const SoftCard(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Row(
                  children: [
                    SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    SizedBox(width: 12),
                    Expanded(child: Text('Memuat ringkasan server…')),
                  ],
                ),
              ),
              const SizedBox(height: 18),
            ] else if (_metrics != null && !_metrics!.isEmpty) ...[
              SoftCard(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                child: Row(
                  children: [
                    Expanded(
                      child: _SummaryStat(
                        label: 'CPU',
                        value: '${_metrics!.cpuPercent.toStringAsFixed(0)}%',
                        danger: _metrics!.cpuPercent >= 85,
                      ),
                    ),
                    _statDivider(context),
                    Expanded(
                      child: _SummaryStat(
                        label: 'RAM',
                        value: '${_metrics!.memPercent.toStringAsFixed(0)}%',
                        danger: _metrics!.memPercent >= 85,
                      ),
                    ),
                    _statDivider(context),
                    Expanded(
                      child: _SummaryStat(
                        label: 'Disk',
                        value: '${_metrics!.diskPercent.toStringAsFixed(0)}%',
                        danger: _metrics!.diskPercent >= 85,
                      ),
                    ),
                    _statDivider(context),
                    Expanded(
                      flex: 2,
                      child: _SummaryStat(
                        label: 'Uptime',
                        value: _shortUptime(_metrics!.uptime),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ],
            _SectionLabel('DIAGNOSTIK & LAYANAN'),
            const SizedBox(height: 8),
            SoftCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  _ToolRow(
                    icon: Icons.receipt_long_outlined,
                    title: L10n.t('ops.logs'),
                    subtitle: 'Journalctl, file log, & live tail',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const LogsScreen()),
                    ),
                  ),
                  Divider(height: 1, indent: 48, color: context.border),
                  _ToolRow(
                    icon: Icons.inventory_2_outlined,
                    title: L10n.t('ops.docker'),
                    subtitle: 'Container, image, & Compose',
                    trailingTag:
                        _dockerAvailable ? null : L10n.t('ops.unavailable'),
                    trailingTagColor: Palette.crimson,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const DockerScreen()),
                    ),
                  ),
                  Divider(height: 1, indent: 48, color: context.border),
                  _ToolRow(
                    icon: Icons.memory_outlined,
                    title: L10n.t('ops.processes'),
                    subtitle: 'Pantau CPU/RAM & hentikan proses',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const ProcessesScreen(),
                      ),
                    ),
                  ),
                  Divider(height: 1, indent: 48, color: context.border),
                  _ToolRow(
                    icon: Icons.health_and_safety_outlined,
                    title: 'VPS Doctor',
                    subtitle: 'Audit disk, memori, service, & Docker',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const DoctorScreen()),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            _SectionLabel('KEAMANAN & OPERASIONAL'),
            const SizedBox(height: 8),
            SoftCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  _ToolRow(
                    icon: Icons.verified_user_outlined,
                    title: 'SSL & domain',
                    subtitle: 'Sertifikat, status HTTP, redirect, & HSTS',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const SslMonitorScreen(),
                      ),
                    ),
                  ),
                  Divider(height: 1, indent: 48, color: context.border),
                  _ToolRow(
                    icon: Icons.shield_outlined,
                    title: 'Panel keamanan',
                    subtitle: 'Firewall, fail2ban, port terbuka, & SSH',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const SecurityScreen()),
                    ),
                  ),
                  Divider(height: 1, indent: 48, color: context.border),
                  _ToolRow(
                    icon: Icons.swap_vert_rounded,
                    title: 'Antrean transfer',
                    subtitle: 'Unggah & unduh SFTP dengan progres',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const TransfersScreen(),
                      ),
                    ),
                  ),
                  Divider(height: 1, indent: 48, color: context.border),
                  _ToolRow(
                    icon: Icons.history_rounded,
                    title: 'Audit log',
                    subtitle: 'Riwayat perintah & aksi berisiko',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const AuditLogScreen()),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            _SectionLabel('AKSES CEPAT'),
            const SizedBox(height: 8),
            SoftCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  _ToolRow(
                    icon: Icons.terminal_rounded,
                    title: L10n.t('dash.terminal'),
                    subtitle: 'Shell SSH + extra keys',
                    onTap: () => Navigator.of(context).pushNamed('/terminal'),
                  ),
                  Divider(height: 1, indent: 48, color: context.border),
                  _ToolRow(
                    icon: Icons.folder_outlined,
                    title: L10n.t('nav.files'),
                    subtitle: 'SFTP, editor, & batch transfer',
                    onTap: () => Navigator.of(context).pushNamed('/files'),
                  ),
                  Divider(height: 1, indent: 48, color: context.border),
                  _ToolRow(
                    icon: Icons.chat_bubble_outline_rounded,
                    title: L10n.t('ai.title'),
                    subtitle: L10n.t('ai.copilotTitle'),
                    onTap: () => Navigator.of(context).pushNamed('/ai'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _statDivider(BuildContext context) => Container(
        width: 1,
        height: 28,
        margin: const EdgeInsets.symmetric(horizontal: 10),
        color: context.border,
      );

  static String _shortUptime(String value) {
    final clean = value.replaceAll('up ', '').split(',').first.trim();
    if (clean.isEmpty) return '—';
    return clean;
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;

  const _SectionLabel(this.text);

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

class _SummaryStat extends StatelessWidget {
  final String label;
  final String value;
  final bool danger;

  const _SummaryStat({
    required this.label,
    required this.value,
    this.danger = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: context.theme.textTheme.bodySmall?.copyWith(fontSize: 11),
        ),
        const SizedBox(height: 3),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            maxLines: 1,
            softWrap: false,
            style: context.theme.textTheme.titleMedium?.copyWith(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: danger ? Palette.crimson : context.text,
            ),
          ),
        ),
      ],
    );
  }
}

class _ToolRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? trailingTag;
  final Color? trailingTagColor;
  final VoidCallback onTap;

  const _ToolRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailingTag,
    this.trailingTagColor,
  });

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
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            if (trailingTag != null) ...[
              const SizedBox(width: 8),
              Text(
                trailingTag!,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: trailingTagColor ?? context.textSoft,
                ),
              ),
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
