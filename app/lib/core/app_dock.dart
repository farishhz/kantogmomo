import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/l10n.dart';
import '../core/theme.dart';

/// Aksi cepat server (Terminal, Tools, Backup, Restart).
enum DockAction { terminal, tools, backup, restart }

class _NavItem {
  const _NavItem(this.icon, this.activeIcon, this.label);

  final IconData icon;
  final IconData activeIcon;
  final String label;
}

/// Bilah navigasi bawah flat edge-to-edge minimalis ala iOS / Linear / TransGood:
/// - Tanpa kapsul melayang, tanpa pil warna di tiap tab, tanpa tombol ekstra ramai.
/// - Latar bersih solid + garis hairline 1px di sisi atas + indikator aktif halus.
class AppDock extends StatelessWidget {
  const AppDock({
    super.key,
    required this.index,
    required this.onDestination,
    required this.onAction,
    required this.onSettings,
  });

  final int index;
  final ValueChanged<int> onDestination;
  final ValueChanged<DockAction> onAction;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final items = <_NavItem>[
      _NavItem(
        Icons.grid_view_outlined,
        Icons.grid_view_rounded,
        L10n.t('nav.dashboard'),
      ),
      const _NavItem(
        Icons.layers_outlined,
        Icons.layers_rounded,
        'Kontrol',
      ),
      _NavItem(
        Icons.folder_outlined,
        Icons.folder_rounded,
        L10n.t('nav.files'),
      ),
      _NavItem(
        Icons.chat_bubble_outline_rounded,
        Icons.chat_bubble_rounded,
        L10n.t('nav.ai'),
      ),
      const _NavItem(
        Icons.terminal_rounded,
        Icons.terminal_rounded,
        'Terminal',
      ),
    ];

    return Container(
      decoration: BoxDecoration(
        color: context.surface,
        border: Border(
          top: BorderSide(color: context.border, width: 1),
        ),
      ),
      child: SafeArea(
        top: false,
        left: false,
        right: false,
        child: SizedBox(
          height: 58,
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: _FlatNavTab(
                    item: items[i],
                    active: i == index,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      onDestination(i);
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

/// Sheet aksi cepat minimalis yang dipanggil dari tombol kanan atas header.
void showQuickActionsSheet(
  BuildContext context,
  ValueChanged<DockAction> onAction,
) {
  HapticFeedback.selectionClick();
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: context.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              L10n.t('dash.quickActions'),
              style: ctx.theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 2),
            Text(
              L10n.t('dash.quickSub'),
              style: ctx.theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            _SheetRow(
              icon: Icons.terminal_rounded,
              label: L10n.t('dash.terminal'),
              subtitle: 'SSH interactive shell',
              onTap: () {
                Navigator.of(ctx).pop();
                onAction(DockAction.terminal);
              },
            ),
            Divider(height: 1, color: ctx.border),
            _SheetRow(
              icon: Icons.monitor_heart_outlined,
              label: L10n.t('ops.title'),
              subtitle: L10n.t('ops.subtitle'),
              onTap: () {
                Navigator.of(ctx).pop();
                onAction(DockAction.tools);
              },
            ),
            Divider(height: 1, color: ctx.border),
            _SheetRow(
              icon: Icons.save_outlined,
              label: L10n.t('dash.backup'),
              subtitle: L10n.t('dash.backupSub'),
              onTap: () {
                Navigator.of(ctx).pop();
                onAction(DockAction.backup);
              },
            ),
            Divider(height: 1, color: ctx.border),
            _SheetRow(
              icon: Icons.restart_alt_rounded,
              label: L10n.t('dash.restart'),
              subtitle: L10n.t('dash.restartBody'),
              destructive: true,
              onTap: () {
                Navigator.of(ctx).pop();
                onAction(DockAction.restart);
              },
            ),
          ],
        ),
      ),
    ),
  );
}

class _FlatNavTab extends StatelessWidget {
  const _FlatNavTab({
    required this.item,
    required this.active,
    required this.onTap,
  });

  final _NavItem item;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = active ? context.text : context.textSoft;
    return Semantics(
      selected: active,
      button: true,
      child: InkWell(
        onTap: onTap,
        splashColor: Colors.transparent,
        highlightColor: context.text.withValues(alpha: 0.04),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              width: active ? 20 : 0,
              height: 2,
              margin: const EdgeInsets.only(bottom: 6),
              decoration: BoxDecoration(
                color: context.text,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Icon(
              active ? item.activeIcon : item.icon,
              size: 20,
              color: color,
            ),
            const SizedBox(height: 3),
            Text(
              item.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetRow extends StatelessWidget {
  const _SheetRow({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.onTap,
    this.destructive = false,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final VoidCallback onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final fg = destructive ? Palette.crimson : context.text;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Icon(icon, size: 20, color: fg),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: fg,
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
