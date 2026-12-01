import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/models.dart';
import '../services/audit_service.dart';
import '../state/app_state.dart';
import '../widgets/momo_banner.dart';

class ServicesScreen extends StatefulWidget {
  const ServicesScreen({super.key});

  @override
  State<ServicesScreen> createState() => _ServicesScreenState();
}

class _ServicesScreenState extends State<ServicesScreen> {
  Map<String, String> _statuses = {};
  String? _busyUnit;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final state = context.read<AppState>();
    try {
      final result = await state.probe.serviceStatuses(state.services);
      if (!mounted) return;
      setState(() {
        _statuses = result;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _act(ServiceDef service, String action) async {
    setState(() => _busyUnit = service.unit);
    final ssh = context.read<AppState>().ssh;
    try {
      String custom = '';
      if (service.isCustom) {
        switch (action) {
          case 'start':
            custom = service.startCommand;
          case 'stop':
            custom = service.stopCommand;
          case 'restart':
            custom = service.restartCommand;
        }
      }
      final output = custom.isNotEmpty
          ? await ssh.run(custom)
          : await ssh.systemctl(action, service.unit);
      AuditService.record(
        'Layanan $action',
        '${service.name} (${service.unit})',
        server: context.read<AppState>().serverKey,
        risk: action == 'start' ? 'safe' : 'warn',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            output.isEmpty
                ? '${service.name}: $action berhasil'
                : output.length > 160
                    ? '${output.substring(0, 160)}…'
                    : output,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Gagal: $e')));
    } finally {
      if (mounted) setState(() => _busyUnit = null);
      await _load();
    }
  }

  Future<void> _showLogs(ServiceDef service) async {
    final ssh = context.read<AppState>().ssh;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.75,
        maxChildSize: 0.92,
        minChildSize: 0.4,
        builder: (_, controller) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: sheetContext.border,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text('Log ${service.name}',
                  style: sheetContext.theme.textTheme.titleLarge),
              const SizedBox(height: 4),
              Text('journalctl -u ${service.unit}',
                  style: sheetContext.theme.textTheme.bodySmall),
              const SizedBox(height: 14),
              Expanded(
                child: FutureBuilder<String>(
                  future: service.logCommand.isNotEmpty
                      ? ssh.run(service.logCommand, includeStderr: true)
                      : ssh.readLog(service.unit),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snapshot.hasError) {
                      return Center(child: Text('Gagal: ${snapshot.error}'));
                    }
                    final log = snapshot.data?.isEmpty ?? true
                        ? 'Tidak ada log untuk layanan ini.'
                        : snapshot.data!;
                    return SingleChildScrollView(
                      controller: controller,
                      child: SelectableText(
                        log,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11.5,
                          height: 1.45,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final services = context.watch<AppState>().services;
    final onlineCount =
        services.where((s) => _statuses[s.unit] == 'active').length;

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    L10n.t('nav.services'),
                    style: context.theme.textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: L10n.t('common.refresh'),
                  onPressed: _load,
                  icon: Icon(Icons.refresh_rounded, size: 20, color: context.text),
                ),
              ],
            ),
            const SizedBox(height: 12),
            MomoFeatureBanner(
              assetPath: 'assets/momo/banner-services.webp',
              eyebrow: 'systemd · Kontrol Unit',
              eyebrowDotColor: services.isEmpty
                  ? context.textSoft
                  : (onlineCount == services.length
                      ? Palette.teal
                      : Palette.amber),
              title: services.isEmpty
                  ? 'Layanan Server'
                  : '$onlineCount dari ${services.length} aktif',
              subtitle: 'Pantau, restart cepat, atau buka log journalctl 1-ketuk.',
              height: 126,
            ),
            const SizedBox(height: 18),
            if (_loading && services.isNotEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
              )
            else if (services.isEmpty)
              SoftCard(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
                child: Column(
                  children: [
                    Icon(Icons.dns_outlined, size: 26, color: context.textSoft),
                    const SizedBox(height: 10),
                    Text(
                      'Belum ada layanan terdaftar',
                      style: context.theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Tambahkan unit systemd lewat Pengaturan → Kelola Layanan.',
                      textAlign: TextAlign.center,
                      style: context.theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              )
            else ...[
              Padding(
                padding: const EdgeInsets.only(left: 2, bottom: 8),
                child: Text(
                  'UNIT TERPANTAU',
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
                    for (var i = 0; i < services.length; i++) ...[
                      if (i > 0)
                        Divider(height: 1, indent: 46, color: context.border),
                      _ServiceCompactRow(
                        service: services[i],
                        status: _statuses[services[i].unit] ?? 'unknown',
                        busy: _busyUnit == services[i].unit,
                        onRestart: () => _act(services[i], 'restart'),
                        onAction: (action) {
                          if (action == 'log') {
                            _showLogs(services[i]);
                          } else {
                            _act(services[i], action);
                          }
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ServiceCompactRow extends StatelessWidget {
  const _ServiceCompactRow({
    required this.service,
    required this.status,
    required this.busy,
    required this.onRestart,
    required this.onAction,
  });

  final ServiceDef service;
  final String status;
  final bool busy;
  final VoidCallback onRestart;
  final ValueChanged<String> onAction;

  @override
  Widget build(BuildContext context) {
    final active = status == 'active';
    final dotColor = active
        ? Palette.teal
        : (status == 'unknown' || status.isEmpty
            ? context.textSoft
            : Palette.crimson);

    return InkWell(
      onTap: () => onAction('log'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
        child: Row(
          children: [
            Icon(iconFor(service.iconKey), size: 19, color: context.text),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          service.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: dotColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    service.description.isEmpty
                        ? service.unit
                        : '${service.unit} · ${service.description}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            if (busy)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 12),
                child: SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            else ...[
              IconButton(
                tooltip: 'Restart',
                onPressed: onRestart,
                icon: Icon(
                  Icons.restart_alt_rounded,
                  size: 18,
                  color: context.textSoft,
                ),
              ),
              PopupMenuButton<String>(
                icon: Icon(
                  Icons.more_vert_rounded,
                  size: 18,
                  color: context.textSoft,
                ),
                onSelected: onAction,
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'start', child: Text('Start')),
                  PopupMenuItem(value: 'restart', child: Text('Restart')),
                  PopupMenuItem(value: 'log', child: Text('Lihat Log')),
                  PopupMenuItem(
                    value: 'stop',
                    child: Text('Stop', style: TextStyle(color: Palette.crimson)),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
