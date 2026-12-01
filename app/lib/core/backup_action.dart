import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../services/audit_service.dart';
import '../state/app_state.dart';
import 'l10n.dart';
import 'theme.dart';

/// Dialog perintah backup per server agar tidak bergantung pada path script
/// yang hardcoded. Perintah terakhir yang dijalankan disimpan per profil server.
Future<void> runBackupDialog(BuildContext context) async {
  HapticFeedback.mediumImpact();
  final state = context.read<AppState>();
  final serverKey = state.serverKey ?? 'default';
  final saved = await state.store.loadBackupCommand(serverKey);
  if (!context.mounted) return;

  final controller = TextEditingController(text: saved);
  String? command;
  try {
    command = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(L10n.t('dash.backupTitle')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(L10n.t('dash.backupBody')),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              minLines: 1,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: L10n.t('dash.backupCommand'),
                hintText: 'bash ~/scripts/backup-db.sh',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(L10n.t('common.cancel')),
          ),
          FilledButton(
            onPressed: () {
              final value = controller.text.trim();
              if (value.isEmpty) return;
              Navigator.pop(ctx, value);
            },
            child: Text(L10n.t('common.run')),
          ),
        ],
      ),
    );
  } finally {
    controller.dispose();
  }

  if (command == null || command.isEmpty || !context.mounted) return;
  await state.store.saveBackupCommand(serverKey, command);
  try {
    final output = await state.ssh.runLong(
      '$command 2>&1',
      timeout: const Duration(minutes: 5),
    );
    AuditService.instance.log(
      'Jalankan backup',
      command,
      server: state.serverKey,
      risk: 'warn',
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          output.isEmpty
              ? L10n.t('dash.backupDone')
              : output.substring(0, output.length.clamp(0, 200)),
        ),
      ),
    );
  } catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(L10n.t('common.failed', {'error': '$e'}))),
    );
  }
}
