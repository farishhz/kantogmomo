import 'ssh_service.dart';

/// Satu tamu Proxmox VE: VM (KVM `qm`) atau Container (LXC `pct`).
class ProxmoxGuest {
  final int vmid;
  final String name;
  final String type; // 'vm' atau 'lxc'
  final String status; // 'running' / 'stopped' / lainnya
  final String memory;

  const ProxmoxGuest({
    required this.vmid,
    required this.name,
    required this.type,
    required this.status,
    this.memory = '',
  });

  bool get running => status.toLowerCase() == 'running';
}

/// Hasil pemindaian node Proxmox VE lewat SSH (`qm` / `pct`).
class ProxmoxSnapshot {
  final bool available;
  final String version;
  final List<ProxmoxGuest> guests;

  const ProxmoxSnapshot({
    required this.available,
    this.version = '',
    this.guests = const [],
  });
}

/// Layanan ringan manajemen Proxmox VE langsung via SSH (`qm` & `pct`)
/// tanpa perlu membuat API token REST terpisah.
class ProxmoxService {
  ProxmoxService(this.ssh);

  final SshService ssh;

  Future<ProxmoxSnapshot> fetch() async {
    final probe = await ssh.run(
      'if command -v qm >/dev/null 2>&1 || command -v pct >/dev/null 2>&1; then '
      'echo "PVE_OK"; '
      'pveversion 2>/dev/null | head -n 1; '
      'echo "---QM---"; qm list 2>/dev/null || true; '
      'echo "---PCT---"; pct list 2>/dev/null || true; '
      'else echo "PVE_NO"; fi',
    );
    if (!probe.contains('PVE_OK')) {
      return const ProxmoxSnapshot(available: false);
    }

    final version = _extractBetween(probe, 'PVE_OK', '---QM---').trim();
    final qmRaw = _extractBetween(probe, '---QM---', '---PCT---');
    final pctRaw = _extractAfter(probe, '---PCT---');

    final guests = <ProxmoxGuest>[
      ...parseQmList(qmRaw),
      ...parsePctList(pctRaw),
    ]..sort((a, b) => a.vmid.compareTo(b.vmid));

    return ProxmoxSnapshot(available: true, version: version, guests: guests);
  }

  /// Menjalankan aksi (`start`, `shutdown`, `reboot`, `stop`) pada VM atau LXC.
  Future<String> control(ProxmoxGuest guest, String action) async {
    const allowed = {'start', 'shutdown', 'reboot', 'stop'};
    if (!allowed.contains(action)) {
      throw ArgumentError('Aksi Proxmox tidak valid: $action');
    }
    final bin = guest.type == 'lxc' ? 'pct' : 'qm';
    return ssh.run('$bin $action ${guest.vmid}', includeStderr: true);
  }

  static List<ProxmoxGuest> parseQmList(String raw) {
    final out = <ProxmoxGuest>[];
    for (final line in raw.split('\n')) {
      final t = line.trim();
      if (t.isEmpty || t.startsWith('VMID')) continue;
      final parts = t.split(RegExp(r'\s+'));
      if (parts.length < 3) continue;
      final id = int.tryParse(parts[0]);
      if (id == null) continue;
      final mem = parts.length >= 4 ? '${parts[3]} MB' : '';
      out.add(ProxmoxGuest(
        vmid: id,
        name: parts[1],
        type: 'vm',
        status: parts[2],
        memory: mem,
      ));
    }
    return out;
  }

  static List<ProxmoxGuest> parsePctList(String raw) {
    final out = <ProxmoxGuest>[];
    for (final line in raw.split('\n')) {
      final t = line.trim();
      if (t.isEmpty || t.startsWith('VMID')) continue;
      final parts = t.split(RegExp(r'\s+'));
      if (parts.length < 2) continue;
      final id = int.tryParse(parts[0]);
      if (id == null) continue;
      final status = parts[1];
      final name = parts.length >= 3 ? parts.last : 'ct-$id';
      out.add(ProxmoxGuest(
        vmid: id,
        name: name,
        type: 'lxc',
        status: status,
      ));
    }
    return out;
  }

  static String _extractBetween(String src, String start, String end) {
    final s = src.indexOf(start);
    if (s < 0) return '';
    final from = s + start.length;
    final e = src.indexOf(end, from);
    return e < 0 ? src.substring(from) : src.substring(from, e);
  }

  static String _extractAfter(String src, String marker) {
    final s = src.indexOf(marker);
    if (s < 0) return '';
    return src.substring(s + marker.length);
  }
}
