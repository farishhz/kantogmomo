import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../core/widgets.dart';
import '../services/audit_service.dart';
import '../services/proxmox_service.dart';
import '../state/app_state.dart';
import '../widgets/momo_banner.dart';

/// Panel Proxmox VE cepat (KVM VM + LXC Container via `qm`/`pct`).
class ProxmoxScreen extends StatefulWidget {
  const ProxmoxScreen({super.key});

  @override
  State<ProxmoxScreen> createState() => _ProxmoxScreenState();
}

class _ProxmoxScreenState extends State<ProxmoxScreen> {
  ProxmoxSnapshot? _snapshot;
  bool _loading = true;
  int? _busyVmid;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final state = context.read<AppState>();
    try {
      final snap = await ProxmoxService(state.ssh).fetch();
      if (!mounted) return;
      setState(() {
        _snapshot = snap;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Gagal memeriksa Proxmox: $e';
        _loading = false;
      });
    }
  }

  Future<void> _act(ProxmoxGuest guest, String action) async {
    if (action == 'stop' || action == 'reboot') {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: ctx.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text('${action == 'stop' ? 'Hentikan' : 'Reboot'} ${guest.name}?'),
          content: Text(
            '${guest.type.toUpperCase()} #${guest.vmid} akan menerima perintah $action.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              style: action == 'stop'
                  ? FilledButton.styleFrom(backgroundColor: Palette.crimson)
                  : null,
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(action == 'stop' ? 'Stop' : 'Reboot'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }

    setState(() => _busyVmid = guest.vmid);
    final state = context.read<AppState>();
    try {
      await ProxmoxService(state.ssh).control(guest, action);
      AuditService.instance.log(
        'Proxmox ${guest.type.toUpperCase()} $action',
        '${guest.name} (VMID ${guest.vmid})',
        server: state.serverKey,
        risk: action == 'stop' ? 'warning' : 'info',
      );
      await Future<void>.delayed(const Duration(milliseconds: 900));
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal $action #${guest.vmid}: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busyVmid = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final snap = _snapshot;
    final guests = snap?.guests ?? const <ProxmoxGuest>[];
    final runningCount = guests.where((g) => g.running).length;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
        children: [
          MomoFeatureBanner(
            assetPath: 'assets/momo/banner-server.webp',
            eyebrow: snap?.available == true
                ? 'Proxmox VE · qm & pct'
                : 'Proxmox VE · Deteksi Otomatis',
            eyebrowDotColor:
                snap?.available == true ? Palette.teal : context.textSoft,
            title: snap?.available == true
                ? '$runningCount dari ${guests.length} aktif'
                : 'Node Proxmox',
            subtitle: snap?.available == true
                ? (snap!.version.isEmpty ? 'Kontrol VM & LXC 1-ketuk' : snap.version)
                : 'Menampilkan VM & LXC bila server ini menjalankan Proxmox VE.',
            height: 122,
          ),
          const SizedBox(height: 16),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 42),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else if (_error != null)
            SoftCard(
              child: Row(
                children: [
                  const Icon(Icons.error_outline_rounded,
                      size: 18, color: Palette.crimson),
                  const SizedBox(width: 10),
                  Expanded(child: Text(_error!, style: const TextStyle(fontSize: 12.5))),
                  IconButton(
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    onPressed: _load,
                  ),
                ],
              ),
            )
          else if (snap == null || !snap.available)
            SoftCard(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 30),
              child: Column(
                children: [
                  Icon(Icons.layers_outlined, size: 28, color: context.textSoft),
                  const SizedBox(height: 10),
                  Text(
                    'Bukan node Proxmox VE',
                    style: context.theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Perintah qm dan pct tidak ditemukan di server ini. Hubungkan ke node Proxmox untuk mengontrol VM & LXC.',
                    textAlign: TextAlign.center,
                    style: context.theme.textTheme.bodySmall?.copyWith(height: 1.45),
                  ),
                ],
              ),
            )
          else if (guests.isEmpty)
            SoftCard(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Text(
                  'Belum ada VM atau container LXC di node ini.',
                  style: context.theme.textTheme.bodySmall,
                ),
              ),
            )
          else ...[
            Padding(
              padding: const EdgeInsets.only(left: 2, bottom: 8),
              child: Text(
                'VM & CONTAINER LXC',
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
                  for (var i = 0; i < guests.length; i++) ...[
                    if (i > 0)
                      Divider(height: 1, indent: 46, color: context.border),
                    _GuestRow(
                      guest: guests[i],
                      busy: _busyVmid == guests[i].vmid,
                      onAction: (a) => _act(guests[i], a),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _GuestRow extends StatelessWidget {
  const _GuestRow({
    required this.guest,
    required this.busy,
    required this.onAction,
  });

  final ProxmoxGuest guest;
  final bool busy;
  final ValueChanged<String> onAction;

  @override
  Widget build(BuildContext context) {
    final dotColor = guest.running ? Palette.teal : context.textSoft;
    final meta = StringBuffer('${guest.type.toUpperCase()} #${guest.vmid}');
    if (guest.memory.isNotEmpty) meta.write(' · ${guest.memory}');
    meta.write(' · ${guest.status}');

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
      child: Row(
        children: [
          Icon(
            guest.type == 'lxc'
                ? Icons.inventory_2_outlined
                : Icons.computer_outlined,
            size: 19,
            color: context.text,
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        guest.name,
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
                  meta.toString(),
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
              tooltip: guest.running ? 'Reboot' : 'Start',
              onPressed: () => onAction(guest.running ? 'reboot' : 'start'),
              icon: Icon(
                guest.running
                    ? Icons.restart_alt_rounded
                    : Icons.play_arrow_rounded,
                size: 19,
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
                PopupMenuItem(value: 'shutdown', child: Text('Shutdown (Halus)')),
                PopupMenuItem(value: 'reboot', child: Text('Reboot')),
                PopupMenuItem(
                  value: 'stop',
                  child: Text('Stop Paksa', style: TextStyle(color: Palette.crimson)),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
