import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/l10n.dart';
import '../core/live_log.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/ops_models.dart';
import '../services/audit_service.dart';
import '../services/ops_service.dart';
import '../state/app_state.dart';
import 'compose_editor_screen.dart';
import 'container_files_screen.dart';
import 'terminal_screen.dart';

enum _Section { containers, images, compose }

class DockerScreen extends StatefulWidget {
  const DockerScreen({super.key});

  @override
  State<DockerScreen> createState() => _DockerScreenState();
}

class _DockerScreenState extends State<DockerScreen> {
  late final DockerService _service;
  DockerOverview? _overview;
  Map<String, DockerContainer> _stats = {};
  _Section _section = _Section.containers;
  bool _onlyRunning = false;
  bool _loading = true;
  bool _busy = false;
  bool _liveStats = true;
  String? _error;
  Timer? _statsTimer;

  @override
  void initState() {
    super.initState();
    _service = DockerService(context.read<AppState>().ssh);
    _load();
    _statsTimer = Timer.periodic(const Duration(seconds: 8), (_) {
      if (!mounted || !_liveStats || !(_overview?.available ?? false)) return;
      _loadStats(silent: true);
    });
  }

  @override
  void dispose() {
    _statsTimer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final overview = await _service.overview();
      if (!mounted) return;
      setState(() {
        _overview = overview;
        _loading = false;
        _error = overview.available ? null : overview.error;
      });
      if (overview.available) await _loadStats(silent: true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  Future<void> _loadStats({bool silent = false}) async {
    if (!(_overview?.available ?? false)) return;
    try {
      final stats = await _service.stats();
      if (!mounted) return;
      setState(() => _stats = stats);
    } catch (e) {
      if (!silent && mounted) setState(() => _error = '$e');
    }
  }

  Future<bool> _confirm(String title, String body,
      {bool destructive = false}) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(L10n.t('common.cancel')),
          ),
          FilledButton(
            style: destructive
                ? FilledButton.styleFrom(backgroundColor: Palette.rose)
                : null,
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(L10n.t('common.run')),
          ),
        ],
      ),
    );
    return result == true;
  }

  Future<void> _act(String action, DockerContainer container) async {
    final destructive = action == 'stop' || action == 'restart';
    if (destructive &&
        !await _confirm(
          '$action ${container.name}?',
          L10n.t('docker.actions'),
          destructive: true,
        )) {
      return;
    }
    if (!mounted) return;
    setState(() => _busy = true);
    try {
      final output = await _service.action(action, container.name);
      AuditService.record(
        'Docker: $action',
        container.name,
        server: context.read<AppState>().serverKey,
        risk: destructive ? 'warn' : 'safe',
      );
      if (!mounted) return;
      _toast(output);
      await _load(silent: true);
    } catch (e) {
      if (!mounted) return;
      _toast(L10n.t('common.failed', {'error': '$e'}));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove(DockerContainer container) async {
    final controller = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(L10n.t('docker.remove')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(L10n.t('docker.confirmRemove', {'name': container.name})),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              autofocus: true,
              decoration: InputDecoration(
                labelText: container.name,
                prefixIcon: const Icon(Icons.delete_forever_rounded),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(L10n.t('common.cancel')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Palette.rose),
            onPressed: () => Navigator.pop(
              ctx,
              controller.text.trim() == container.name,
            ),
            child: Text(L10n.t('docker.remove')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final output = await _service.remove(container.name);
      AuditService.record(
        'Hapus container',
        container.name,
        server: context.read<AppState>().serverKey,
        risk: 'danger',
      );
      if (!mounted) return;
      _toast(output);
      await _load(silent: true);
    } catch (e) {
      if (!mounted) return;
      _toast(L10n.t('common.failed', {'error': '$e'}));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openLogs(DockerContainer container) async {
    await showTailLogSheet(
      context,
      title: container.name,
      subtitle: container.image,
      load: () => _service.logs(container.name),
      follow: () => _service.followLogs(container.name),
    );
  }

  Future<void> _openShell(DockerContainer container) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => TerminalScreen(
          initialCommand: 'docker exec -it ${container.name} sh || '
              'docker exec -it ${container.name} bash',
        ),
      ),
    );
  }

  Future<void> _openFiles(DockerContainer container) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            ContainerFilesScreen(service: _service, container: container.name),
      ),
    );
  }

  Future<void> _openComposeEditor(DockerComposeProject project) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            ComposeEditorScreen(service: _service, project: project),
      ),
    );
  }

  Future<void> _prune(String kind) async {
    final images = kind == 'images';
    if (!await _confirm(
      images ? L10n.t('docker.pruneImages') : L10n.t('docker.pruneVolumes'),
      images
          ? L10n.t('docker.pruneImagesBody')
          : L10n.t('docker.pruneVolumesBody'),
      destructive: true,
    )) {
      return;
    }
    setState(() => _busy = true);
    try {
      final output =
          images ? await _service.pruneImages() : await _service.pruneVolumes();
      if (!mounted) return;
      _toast(output);
      await _load(silent: true);
    } catch (e) {
      if (!mounted) return;
      _toast(L10n.t('common.failed', {'error': '$e'}));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _composeAction(
      String action, DockerComposeProject project) async {
    if (action == 'down' &&
        !await _confirm(
          '${L10n.t('docker.composeDown')} ${project.name}?',
          L10n.t('docker.compose'),
          destructive: true,
        )) {
      return;
    }
    setState(() => _busy = true);
    try {
      final output = await _service.composeAction(action, project);
      AuditService.record(
        'Docker compose $action',
        project.name,
        server: context.read<AppState>().serverKey,
        risk: action == 'down' ? 'danger' : 'warn',
      );
      if (!mounted) return;
      _toast(output);
      await _load(silent: true);
    } catch (e) {
      if (!mounted) return;
      _toast(L10n.t('common.failed', {'error': '$e'}));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final overview = _overview;
    return Scaffold(
      appBar: AppBar(
        title: Text(L10n.t('docker.title')),
        actions: [
          IconButton(
            tooltip: _liveStats ? 'Statistik real-time' : 'Statistik manual',
            onPressed: () => setState(() => _liveStats = !_liveStats),
            icon: Icon(
              _liveStats ? Icons.speed_rounded : Icons.speed_outlined,
              color: _liveStats ? Palette.pine : null,
            ),
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'prune-images') _prune('images');
              if (value == 'prune-volumes') _prune('volumes');
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'prune-images',
                child: Text(L10n.t('docker.pruneImages')),
              ),
              PopupMenuItem(
                value: 'prune-volumes',
                child: Text(L10n.t('docker.pruneVolumes')),
              ),
            ],
          ),
          IconButton(
            tooltip: L10n.t('common.refresh'),
            onPressed: _busy ? null : () => _load(),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Stack(
        children: [
          RefreshIndicator(
            onRefresh: _load,
            child: _loading && overview == null
                ? const LoadingState(label: 'Memeriksa Docker…')
                : overview == null || !overview.available
                    ? ListView(
                        padding: const EdgeInsets.all(24),
                        children: [
                          const SizedBox(height: 40),
                          EmptyState(
                            icon: Icons.inventory_2_outlined,
                            color: Palette.rose,
                            title: L10n.t('docker.missing'),
                            body: _error ?? L10n.t('docker.notInstalled'),
                            action: FilledButton.icon(
                              onPressed: () => _load(),
                              icon: const Icon(Icons.refresh_rounded),
                              label: Text(L10n.t('common.retry')),
                            ),
                          ),
                        ],
                      )
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(18, 8, 18, 34),
                        children: [
                          _OverviewHeader(
                            overview: overview,
                            liveStats: _liveStats,
                            onToggleLive: () =>
                                setState(() => _liveStats = !_liveStats),
                          ),
                          const SizedBox(height: 14),
                          _SectionSegmentBar(
                            current: _section,
                            onChanged: (s) => setState(() => _section = s),
                          ),
                          const SizedBox(height: 14),
                          if (_section == _Section.containers) ...[
                            _buildContainers(overview),
                          ] else if (_section == _Section.images) ...[
                            _buildImages(overview),
                          ] else ...[
                            _buildCompose(overview),
                          ],
                        ],
                      ),
          ),
          if (_busy)
            const Positioned(
              left: 0,
              right: 0,
              top: 0,
              child: LinearProgressIndicator(minHeight: 3),
            ),
        ],
      ),
    );
  }

  Widget _buildContainers(DockerOverview overview) {
    final containers = overview.containers
        .where((c) => !_onlyRunning || c.running)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _FilterTab(
              label: '${L10n.t('docker.all')} (${overview.containers.length})',
              active: !_onlyRunning,
              onTap: () => setState(() => _onlyRunning = false),
            ),
            const SizedBox(width: 18),
            _FilterTab(
              label: 'Berjalan (${overview.runningCount})',
              active: _onlyRunning,
              onTap: () => setState(() => _onlyRunning = true),
            ),
            const Spacer(),
            Flexible(
              child: Text(
                _liveStats ? 'Auto 8 dtk' : 'Manual',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: context.textSoft,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (containers.isEmpty)
          EmptyState(
            icon: Icons.inbox_outlined,
            title: L10n.t('docker.empty'),
            body: _onlyRunning ? L10n.t('docker.onlyRunning') : null,
          )
        else
          for (final container in containers)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _ContainerCard(
                container: container,
                stats: _stats[container.name],
                busy: _busy,
                onAction: (action) => _act(action, container),
                onRemove: () => _remove(container),
                onLogs: () => _openLogs(container),
                onShell: () => _openShell(container),
                onFiles: () => _openFiles(container),
              ),
            ),
      ],
    );
  }

  Widget _buildImages(DockerOverview overview) {
    if (overview.images.isEmpty) {
      return EmptyState(
        icon: Icons.layers_clear_outlined,
        title: L10n.t('docker.noImages'),
        action: OutlinedButton.icon(
          onPressed: () => _prune('images'),
          icon: const Icon(Icons.cleaning_services_outlined, size: 17),
          label: Text(L10n.t('docker.pruneImages')),
        ),
      );
    }
    return SoftCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < overview.images.length; i++) ...[
            if (i > 0) Divider(height: 1, indent: 46, color: context.border),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              child: Row(
                children: [
                  Icon(
                    Icons.layers_outlined,
                    size: 19,
                    color: overview.images[i].dangling
                        ? Palette.crimson
                        : context.text,
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          overview.images[i].reference,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${overview.images[i].id} · ${overview.images[i].createdSince}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    overview.images[i].size,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: context.textSoft,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCompose(DockerOverview overview) {
    if (overview.compose.isEmpty) {
      return const EmptyState(
        icon: Icons.account_tree_outlined,
        title: 'Tidak ada compose project.',
        body: 'Project muncul di sini setelah dijalankan dengan Docker Compose.',
      );
    }
    return Column(
      children: [
        for (final project in overview.compose)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SoftCard(
              padding: const EdgeInsets.fromLTRB(15, 14, 15, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: project.running
                              ? Palette.teal
                              : Palette.crimson,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          project.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.theme.textTheme.titleMedium,
                        ),
                      ),
                      Text(
                        project.running ? 'Aktif' : 'Berhenti',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: project.running
                              ? Palette.teal
                              : context.textSoft,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    project.status,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.theme.textTheme.bodySmall,
                  ),
                  if (project.configFiles.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      project.configFiles,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.theme.textTheme.bodySmall?.copyWith(
                        fontFamily: 'monospace',
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Divider(height: 1, color: context.border),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _MiniAction(
                        icon: Icons.play_arrow_rounded,
                        label: L10n.t('docker.composeUp'),
                        color: Palette.teal,
                        onTap: () => _composeAction('up', project),
                      ),
                      _MiniAction(
                        icon: Icons.restart_alt_rounded,
                        label: L10n.t('docker.composeRestart'),
                        color: context.text,
                        onTap: () => _composeAction('restart', project),
                      ),
                      _MiniAction(
                        icon: Icons.stop_rounded,
                        label: L10n.t('docker.composeDown'),
                        color: Palette.crimson,
                        onTap: () => _composeAction('down', project),
                      ),
                      if (DockerService.composePath(project).isNotEmpty)
                        _MiniAction(
                          icon: Icons.edit_note_rounded,
                          label: 'Edit YAML',
                          color: context.text,
                          onTap: () => _openComposeEditor(project),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _OverviewHeader extends StatelessWidget {
  final DockerOverview overview;
  final bool liveStats;
  final VoidCallback onToggleLive;

  const _OverviewHeader({
    required this.overview,
    required this.liveStats,
    required this.onToggleLive,
  });

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: liveStats ? Palette.teal : context.textSoft,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 7),
              Text(
                'DOCKER ENGINE',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.7,
                  color: context.textSoft,
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: onToggleLive,
                child: Text(
                  liveStats ? 'Live · 8 dtk' : 'Manual',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: liveStats ? Palette.teal : context.textSoft,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _HeaderMetric(
                  label: 'Berjalan',
                  value: '${overview.runningCount}/${overview.containers.length}',
                ),
              ),
              Container(width: 1, height: 30, color: context.border),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(left: 14),
                  child: _HeaderMetric(
                    label: 'Image',
                    value: '${overview.images.length}',
                  ),
                ),
              ),
              Container(width: 1, height: 30, color: context.border),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(left: 14),
                  child: _HeaderMetric(
                    label: 'Compose',
                    value: '${overview.compose.length}',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeaderMetric extends StatelessWidget {
  final String label;
  final String value;

  const _HeaderMetric({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: context.theme.textTheme.bodySmall?.copyWith(fontSize: 11),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          maxLines: 1,
          softWrap: false,
          style: context.theme.textTheme.titleMedium?.copyWith(
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _SectionSegmentBar extends StatelessWidget {
  final _Section current;
  final ValueChanged<_Section> onChanged;

  const _SectionSegmentBar({required this.current, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final trackBg = context.isDark
        ? Palette.surfaceDarkAlt
        : const Color(0xFFEBEBEF);
    final activeBg = context.isDark ? const Color(0xFF2E2E36) : Colors.white;

    Widget tab(_Section value, String label) {
      final active = current == value;
      return Expanded(
        child: GestureDetector(
          onTap: () {
            HapticFeedback.selectionClick();
            onChanged(value);
          },
          behavior: HitTestBehavior.opaque,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
            decoration: BoxDecoration(
              color: active ? activeBg : Colors.transparent,
              borderRadius: BorderRadius.circular(9),
              boxShadow: active && !context.isDark
                  ? [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.06),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ]
                  : null,
            ),
            child: Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                color: active ? context.text : context.textSoft,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: trackBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          tab(_Section.containers, 'Container'),
          tab(_Section.images, 'Image'),
          tab(_Section.compose, 'Compose'),
        ],
      ),
    );
  }
}

class _FilterTab extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _FilterTab({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              color: active ? context.text : context.textSoft,
            ),
          ),
          const SizedBox(height: 5),
          AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            height: 2,
            width: active ? 24 : 0,
            color: context.text,
          ),
        ],
      ),
    );
  }
}

class _ContainerCard extends StatelessWidget {
  final DockerContainer container;
  final DockerContainer? stats;
  final bool busy;
  final ValueChanged<String> onAction;
  final VoidCallback onRemove;
  final VoidCallback onLogs;
  final VoidCallback onShell;
  final VoidCallback onFiles;

  const _ContainerCard({
    required this.container,
    required this.stats,
    required this.busy,
    required this.onAction,
    required this.onRemove,
    required this.onLogs,
    required this.onShell,
    required this.onFiles,
  });

  Color get _stateColor {
    if (container.running) return Palette.teal;
    if (container.paused) return Palette.amber;
    return Palette.crimson;
  }

  @override
  Widget build(BuildContext context) {
    final stat = stats;
    final stateLabel = container.state.isEmpty ? 'unknown' : container.state;

    return SoftCard(
      padding: const EdgeInsets.fromLTRB(15, 14, 10, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: _stateColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        container.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        container.image,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  stateLabel,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: container.running ? Palette.teal : context.textSoft,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(left: 19, right: 6),
            child: Text(
              container.status,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.theme.textTheme.bodySmall?.copyWith(fontSize: 11.5),
            ),
          ),
          if (container.ports.isNotEmpty && container.ports != '—') ...[
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.only(left: 19, right: 6),
              child: Text(
                container.ports,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.theme.textTheme.bodySmall?.copyWith(
                  fontSize: 10.5,
                  fontFamily: 'monospace',
                ),
              ),
            ),
          ],
          if (stat != null) ...[
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.only(left: 19, right: 6),
              child: Text(
                [
                  'CPU ${(stat.cpuPercent ?? 0).toStringAsFixed(1)}%',
                  'RAM ${stat.memUsage.isEmpty ? '${(stat.memPercent ?? 0).toStringAsFixed(1)}%' : stat.memUsage}',
                  if ((stat.pids ?? 0) > 0) 'PID ${stat.pids}',
                ].join('  ·  '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: context.textSoft,
                ),
              ),
            ),
          ],
          const SizedBox(height: 11),
          Divider(height: 1, color: context.border),
          const SizedBox(height: 6),
          Row(
            children: [
              if (container.running) ...[
                _MiniAction(
                  icon: Icons.stop_rounded,
                  label: L10n.t('docker.stop'),
                  color: Palette.crimson,
                  onTap: busy ? null : () => onAction('stop'),
                ),
                const SizedBox(width: 8),
                _MiniAction(
                  icon: Icons.restart_alt_rounded,
                  label: L10n.t('docker.restart'),
                  color: context.text,
                  onTap: busy ? null : () => onAction('restart'),
                ),
              ] else ...[
                _MiniAction(
                  icon: Icons.play_arrow_rounded,
                  label: L10n.t('docker.start'),
                  color: Palette.teal,
                  onTap: busy ? null : () => onAction('start'),
                ),
              ],
              const Spacer(),
              IconButton(
                tooltip: L10n.t('docker.logs'),
                onPressed: onLogs,
                icon: Icon(
                  Icons.receipt_long_outlined,
                  size: 19,
                  color: context.textSoft,
                ),
              ),
              PopupMenuButton<String>(
                tooltip: L10n.t('common.more'),
                icon: Icon(
                  Icons.more_horiz_rounded,
                  size: 19,
                  color: context.textSoft,
                ),
                onSelected: (value) {
                  switch (value) {
                    case 'logs':
                      onLogs();
                    case 'shell':
                      onShell();
                    case 'files':
                      onFiles();
                    case 'pause':
                      onAction(container.paused ? 'unpause' : 'pause');
                    case 'remove':
                      onRemove();
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'logs',
                    child: Text(L10n.t('docker.logs')),
                  ),
                  if (container.running)
                    PopupMenuItem(
                      value: 'shell',
                      child: Text(L10n.t('docker.shell')),
                    ),
                  if (container.running)
                    const PopupMenuItem(
                      value: 'files',
                      child: Text('Jelajahi file container'),
                    ),
                  if (container.running)
                    PopupMenuItem(
                      value: 'pause',
                      child: Text(container.paused
                          ? L10n.t('docker.unpause')
                          : L10n.t('docker.pause')),
                    ),
                  PopupMenuItem(
                    value: 'remove',
                    child: Text(
                      L10n.t('docker.remove'),
                      style: const TextStyle(color: Palette.crimson),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;

  const _MiniAction({
    required this.icon,
    required this.label,
    required this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fg = onTap == null ? context.textSoft : color;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap!();
              },
        borderRadius: BorderRadius.circular(9),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: context.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: fg),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
