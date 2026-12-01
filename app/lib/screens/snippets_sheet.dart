import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../services/audit_service.dart';
import '../state/app_state.dart';

/// Satu perintah favorit tersimpan di Brankas Snippet per server.
class CommandSnippet {
  final String id;
  final String title;
  final String command;

  const CommandSnippet({
    required this.id,
    required this.title,
    required this.command,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'command': command,
      };

  factory CommandSnippet.fromJson(Map<String, dynamic> json) => CommandSnippet(
        id: (json['id'] as String?) ?? '${DateTime.now().millisecondsSinceEpoch}',
        title: (json['title'] as String?) ?? 'Snippet',
        command: (json['command'] as String?) ?? '',
      );
}

const defaultCommandSnippets = <CommandSnippet>[
  CommandSnippet(
    id: 'tailscale',
    title: 'Tailscale Status',
    command: 'tailscale status',
  ),
  CommandSnippet(
    id: 'docker_ps',
    title: 'Docker Aktif',
    command: 'docker ps --format "table {{.Names}}\\t{{.Status}}"',
  ),
  CommandSnippet(
    id: 'disk_top',
    title: 'Disk Terbesar',
    command: 'df -hT | grep -v tmpfs',
  ),
  CommandSnippet(
    id: 'pve_ver',
    title: 'Versi Proxmox / OS',
    command: 'pveversion 2>/dev/null || uname -a',
  ),
];

/// Membuka Brankas Snippet perintah kustom per server.
Future<void> showSnippetsSheet(BuildContext context) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => const _SnippetsSheet(),
  );
}

class _SnippetsSheet extends StatefulWidget {
  const _SnippetsSheet();

  @override
  State<_SnippetsSheet> createState() => _SnippetsSheetState();
}

class _SnippetsSheetState extends State<_SnippetsSheet> {
  List<CommandSnippet> _items = [];
  bool _loading = true;
  String? _runningId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  String _key(AppState state) => state.serverKey ?? 'default';

  Future<void> _load() async {
    final state = context.read<AppState>();
    final loaded = await state.store.loadSnippets(_key(state));
    if (!mounted) return;
    setState(() {
      _items = loaded;
      _loading = false;
    });
  }

  Future<void> _addSnippet() async {
    final titleCtrl = TextEditingController();
    final cmdCtrl = TextEditingController();
    final added = await showDialog<CommandSnippet>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Tambah Snippet'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Nama singkat',
                hintText: 'Update Docker Stack',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: cmdCtrl,
              maxLines: 3,
              minLines: 1,
              decoration: const InputDecoration(
                labelText: 'Perintah shell',
                hintText: 'docker compose pull && docker compose up -d',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              final cmd = cmdCtrl.text.trim();
              if (cmd.isEmpty) return;
              final title = titleCtrl.text.trim().isEmpty
                  ? (cmd.length > 24 ? '${cmd.substring(0, 24)}…' : cmd)
                  : titleCtrl.text.trim();
              Navigator.pop(
                ctx,
                CommandSnippet(
                  id: 'sn_${DateTime.now().millisecondsSinceEpoch}',
                  title: title,
                  command: cmd,
                ),
              );
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    titleCtrl.dispose();
    cmdCtrl.dispose();
    if (added == null || !mounted) return;
    final state = context.read<AppState>();
    final next = [added, ..._items];
    await state.store.saveSnippets(_key(state), next);
    setState(() => _items = next);
  }

  Future<void> _deleteSnippet(CommandSnippet s) async {
    final state = context.read<AppState>();
    final next = _items.where((e) => e.id != s.id).toList();
    await state.store.saveSnippets(_key(state), next);
    if (mounted) setState(() => _items = next);
  }

  Future<void> _runSnippet(CommandSnippet s) async {
    if (_runningId != null) return;
    setState(() => _runningId = s.id);
    final state = context.read<AppState>();
    try {
      final out = await state.ssh.run(s.command, includeStderr: true);
      AuditService.instance.log(
        'Snippet: ${s.title}',
        s.command,
        server: state.serverKey,
      );
      if (!mounted) return;
      final clean = out.trim().isEmpty ? '(selesai tanpa output)' : out.trim();
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: ctx.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text(s.title),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 340),
            child: SingleChildScrollView(
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: ctx.isDark
                      ? Palette.surfaceDarkAlt
                      : const Color(0xFFF4F4F5),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: ctx.border),
                ),
                child: SelectableText(
                  clean,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11.5,
                    height: 1.45,
                  ),
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: clean));
                Navigator.pop(ctx);
              },
              child: const Text('Salin'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Tutup'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menjalankan snippet: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _runningId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.72,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Brankas Snippet',
                            style: context.theme.textTheme.titleLarge),
                        Text(
                          'Perintah kustom 1-ketuk tersimpan per server.',
                          style: context.theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _addSnippet,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Tambah'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 28),
                  child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: _items.length,
                    separatorBuilder: (_, __) =>
                        Divider(height: 1, color: context.border),
                    itemBuilder: (_, i) {
                      final s = _items[i];
                      final busy = _runningId == s.id;
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          s.title,
                          style: context.theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        subtitle: Text(
                          s.command,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 11,
                          ),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (busy)
                              const Padding(
                                padding: EdgeInsets.symmetric(horizontal: 10),
                                child: SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                ),
                              )
                            else
                              IconButton(
                                tooltip: 'Jalankan',
                                onPressed: () => _runSnippet(s),
                                icon: Icon(
                                  Icons.play_arrow_rounded,
                                  size: 20,
                                  color: context.text,
                                ),
                              ),
                            IconButton(
                              tooltip: 'Hapus',
                              onPressed: () => _deleteSnippet(s),
                              icon: Icon(
                                Icons.delete_outline_rounded,
                                size: 18,
                                color: context.textSoft,
                              ),
                            ),
                          ],
                        ),
                        onTap: () => _runSnippet(s),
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
}
