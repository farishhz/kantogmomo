import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/models.dart';
import '../services/key_service.dart';
import '../state/app_state.dart';
import '../widgets/momo_banner.dart';
import '../widgets/update_dialog.dart';

/// Host Vault (Login SSH) — desain bersih 2-langkah khas Kantong Momo:
/// - Daftar server tersimpan di halaman utama (ketuk 1x langsung sambung).
/// - Form "+ Tambah Host" dibuka di modal bottom sheet yang ringkas & responsif
///   (mendukung input 1-baris `user@host:port` atau tempel `ssh user@host -p 22`,
///   preset LAN / Tailscale / Publik, dan toggle Password / SSH Key Ed25519).
class ConnectScreen extends StatefulWidget {
  const ConnectScreen({super.key});

  @override
  State<ConnectScreen> createState() => _ConnectScreenState();
}

class _ConnectScreenState extends State<ConnectScreen> {
  final _keyService = KeyService();
  List<ServerProfile> _saved = [];
  String _selectedGroup = 'Semua';
  String? _connectingKey;
  bool _hasKey = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) checkAutoUpdateSilently(context);
    });
  }

  Future<void> _load() async {
    final state = context.read<AppState>();
    try {
      final profiles = await state.store.loadProfiles();
      final hasKey = await _keyService.hasKey();
      final last = state.profile;
      var list = List<ServerProfile>.from(profiles);
      if (last != null &&
          !list.any((p) => p.host == last.host && p.port == last.port)) {
        list.insert(0, last);
      }
      if (!mounted) return;
      setState(() {
        _saved = list;
        _hasKey = hasKey;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<bool> _verifyHost(String type, String fingerprint) async {
    if (!mounted) return false;
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Verifikasi Host SSH'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Sidik jari server baru atau berubah. Pastikan cocok sebelum melanjutkan:',
              style: ctx.theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            Container(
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
                '$type\n$fingerprint',
                style: const TextStyle(fontFamily: 'monospace', fontSize: 11.5),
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
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Percayai & Simpan'),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _connectProfile(ServerProfile profile) async {
    if (_connectingKey != null) return;
    final key = '${profile.host}:${profile.port}';
    setState(() => _connectingKey = key);
    final state = context.read<AppState>();
    try {
      await state.connect(profile, verifyHost: _verifyHost);
      await state.store.upsertProfile(profile);
      if (!mounted) return;
      Navigator.of(context).pushReplacementNamed('/home');
    } catch (_) {
      if (!mounted) return;
      setState(() => _connectingKey = null);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(state.lastError ?? 'Gagal terhubung ke ${profile.host}.'),
        ),
      );
    }
  }

  Future<void> _removeProfile(ServerProfile profile) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Hapus profil server?'),
        content: Text(
          '${profile.name} (${profile.username}@${profile.host}:${profile.port}) akan dihapus dari perangkat ini.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(L10n.t('common.cancel')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Palette.crimson),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(L10n.t('common.delete')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await context.read<AppState>().store.removeProfile(profile.host, profile.port);
    await _load();
  }

  Future<void> _openHostSheet({ServerProfile? editing}) async {
    final result = await showModalBottomSheet<ServerProfile>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => _HostFormSheet(
        initial: editing,
        hasKey: _hasKey,
        keyService: _keyService,
        onKeyGenerated: () => setState(() => _hasKey = true),
      ),
    );
    if (result == null || !mounted) return;
    await context.read<AppState>().store.upsertProfile(result);
    await _load();
    if (!mounted) return;
    await _connectProfile(result);
  }

  List<String> get _groups {
    final set = <String>{};
    for (final p in _saved) {
      if (p.group.trim().isNotEmpty) set.add(p.group.trim());
    }
    return ['Semua', ...set];
  }

  @override
  Widget build(BuildContext context) {
    final groups = _groups;
    final activeGroup = groups.contains(_selectedGroup) ? _selectedGroup : 'Semua';
    final filtered = activeGroup == 'Semua'
        ? _saved
        : _saved.where((p) => p.group.trim() == activeGroup).toList();

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 32),
          children: [
            // Header minimal brand Kantong Momo
            Row(
              children: [
                const Icon(Icons.circle, size: 8, color: Palette.crimson),
                const SizedBox(width: 4),
                const Icon(Icons.circle, size: 8, color: Palette.teal),
                const SizedBox(width: 10),
                Text(
                  'Kantong ',
                  style: context.theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w500,
                    color: context.textSoft,
                  ),
                ),
                Text(
                  'Momo',
                  style: context.theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Spacer(),
                if (_saved.isNotEmpty)
                  TextButton.icon(
                    onPressed: _connectingKey != null ? null : () => _openHostSheet(),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Tambah'),
                    style: TextButton.styleFrom(
                      foregroundColor: context.text,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),

            // Banner Momo TransGood Kartu style
            MomoFeatureBanner(
              assetPath: 'assets/momo/banner-ssh.webp',
              eyebrow: 'Host Vault · SSH & SFTP',
              eyebrowDotColor: Palette.teal,
              title: 'Masuk ke Server',
              subtitle: 'LAN lokal, Tailscale, atau VPS publik langsung dari ponsel.',
              height: 136,
            ),
            const SizedBox(height: 20),

            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
              )
            else if (_saved.isEmpty)
              _EmptyVaultCard(onAdd: () => _openHostSheet())
            else ...[
              // Filter grup minimalis tanpa kapsul
              if (groups.length > 2) ...[
                SizedBox(
                  height: 34,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: groups.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 18),
                    itemBuilder: (_, i) {
                      final g = groups[i];
                      final active = g == activeGroup;
                      return GestureDetector(
                        onTap: () => setState(() => _selectedGroup = g),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              g,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight:
                                    active ? FontWeight.w700 : FontWeight.w500,
                                color: active ? context.text : context.textSoft,
                              ),
                            ),
                            const SizedBox(height: 5),
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              height: 2,
                              width: active ? 22 : 0,
                              color: context.text,
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 10),
              ] else ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Text(
                        'SERVER TERSIMPAN',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.7,
                          color: context.textSoft,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        'Ketuk untuk sambung',
                        style: TextStyle(
                          fontSize: 11,
                          color: context.textSoft,
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              // Daftar Host dalam 1 kartu hairline bersih
              SoftCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (var i = 0; i < filtered.length; i++) ...[
                      if (i > 0)
                        Divider(height: 1, indent: 46, color: context.border),
                      _HostRow(
                        profile: filtered[i],
                        connecting:
                            _connectingKey == '${filtered[i].host}:${filtered[i].port}',
                        disabled: _connectingKey != null,
                        onConnect: () => _connectProfile(filtered[i]),
                        onEdit: () => _openHostSheet(editing: filtered[i]),
                        onDelete: () => _removeProfile(filtered[i]),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: 48,
                child: FilledButton.icon(
                  onPressed: _connectingKey != null ? null : () => _openHostSheet(),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Tambah Host Baru'),
                ),
              ),
            ],

            const SizedBox(height: 22),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.lock_outline_rounded, size: 13, color: context.textSoft),
                const SizedBox(width: 6),
                Text(
                  'Kredensial di Android Keystore · Host-Key Pinning',
                  style: context.theme.textTheme.bodySmall?.copyWith(fontSize: 11),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyVaultCard extends StatelessWidget {
  const _EmptyVaultCard({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(20, 26, 20, 24),
      child: Column(
        children: [
          Icon(Icons.dns_outlined, size: 28, color: context.textSoft),
          const SizedBox(height: 12),
          Text(
            'Belum ada server tersimpan',
            style: context.theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 5),
          Text(
            'Tambahkan node Proxmox LAN, Tailscale, atau VPS publik pertama Anda.',
            textAlign: TextAlign.center,
            style: context.theme.textTheme.bodySmall?.copyWith(height: 1.45),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Tambah Server Pertama'),
            ),
          ),
        ],
      ),
    );
  }
}

class _HostRow extends StatelessWidget {
  const _HostRow({
    required this.profile,
    required this.connecting,
    required this.disabled,
    required this.onConnect,
    required this.onEdit,
    required this.onDelete,
  });

  final ServerProfile profile;
  final bool connecting;
  final bool disabled;
  final VoidCallback onConnect;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final subtitle = StringBuffer('${profile.username}@${profile.host}');
    if (profile.port != 22) subtitle.write(':${profile.port}');
    if (profile.group.trim().isNotEmpty) {
      subtitle.write(' · ${profile.group.trim()}');
    }

    return InkWell(
      onTap: disabled ? null : onConnect,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 13, 6, 13),
        child: Row(
          children: [
            Icon(
              profile.useKey ? Icons.vpn_key_outlined : Icons.dns_outlined,
              size: 19,
              color: context.text,
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    profile.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle.toString(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            if (connecting)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 12),
                child: SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            else
              PopupMenuButton<String>(
                icon: Icon(
                  Icons.more_vert_rounded,
                  size: 18,
                  color: context.textSoft,
                ),
                onSelected: (v) {
                  if (v == 'edit') onEdit();
                  if (v == 'delete') onDelete();
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Edit profil')),
                  PopupMenuItem(
                    value: 'delete',
                    child: Text('Hapus', style: TextStyle(color: Palette.crimson)),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _HostFormSheet extends StatefulWidget {
  const _HostFormSheet({
    required this.initial,
    required this.hasKey,
    required this.keyService,
    required this.onKeyGenerated,
  });

  final ServerProfile? initial;
  final bool hasKey;
  final KeyService keyService;
  final VoidCallback onKeyGenerated;

  @override
  State<_HostFormSheet> createState() => _HostFormSheetState();
}

/// Parsing pintar target SSH:
/// Mendukung `user@host`, `user@host:5656`, `ssh -p 5656 user@host`,
/// `ssh user@host -p5656`, atau IP polos dengan port fallback dari form Port.
({String user, String host, int port, bool hasExplicitPort}) parseSshTarget(
  String raw, {
  int fallbackPort = 22,
}) {
  var s = raw.trim();
  if (s.toLowerCase().startsWith('ssh ')) {
    s = s.substring(4).trim();
  }

  var port = (fallbackPort >= 1 && fallbackPort <= 65535) ? fallbackPort : 22;
  var hasExplicitPort = false;

  // Dukung `-p 5656` maupun `-p5656` di posisi mana saja
  final portFlag = RegExp(r'(?:^|\s)-p\s*(\d+)(?=\s|$)').firstMatch(s);
  if (portFlag != null) {
    final parsed = int.tryParse(portFlag.group(1)!);
    if (parsed != null && parsed >= 1 && parsed <= 65535) {
      port = parsed;
      hasExplicitPort = true;
    }
    s = s.replaceFirst(portFlag.group(0)!, ' ').trim();
  }

  // Ambil token target utama jika user menempel argumen ssh tambahan
  final tokens = s.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
  var target = '';
  for (final tok in tokens) {
    if (!tok.startsWith('-')) {
      target = tok;
      break;
    }
  }

  var user = 'root';
  if (target.contains('@')) {
    final parts = target.split('@');
    if (parts.first.trim().isNotEmpty) user = parts.first.trim();
    target = parts.sublist(1).join('@').trim();
  }

  var host = target;
  final colonIdx = host.lastIndexOf(':');
  if (colonIdx > 0 && !host.contains(']')) {
    final maybePort = int.tryParse(host.substring(colonIdx + 1));
    if (maybePort != null && maybePort >= 1 && maybePort <= 65535) {
      port = maybePort;
      hasExplicitPort = true;
      host = host.substring(0, colonIdx).trim();
    }
  }
  return (user: user, host: host, port: port, hasExplicitPort: hasExplicitPort);
}

class _HostFormSheetState extends State<_HostFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _target;
  late final TextEditingController _port;
  late final TextEditingController _name;
  late final TextEditingController _group;
  late final TextEditingController _password;
  late bool _useKey;
  late bool _hasKey;
  bool _obscure = true;
  String _preset = 'Tailscale';

  @override
  void initState() {
    super.initState();
    final p = widget.initial;
    final initialTarget = p == null ? '' : '${p.username}@${p.host}';
    _target = TextEditingController(text: initialTarget);
    _port = TextEditingController(text: '${p?.port ?? 22}');
    _name = TextEditingController(text: p?.name ?? '');
    _group = TextEditingController(text: p?.group ?? 'Proxmox');
    _password = TextEditingController(text: p?.password ?? '');
    _useKey = p?.useKey ?? false;
    _hasKey = widget.hasKey;
    if (p != null) {
      if (p.host.startsWith('100.')) {
        _preset = 'Tailscale';
      } else if (p.host.startsWith('192.168.') || p.host.startsWith('10.')) {
        _preset = 'LAN';
      } else {
        _preset = 'Publik';
      }
    }
  }

  @override
  void dispose() {
    _target.dispose();
    _port.dispose();
    _name.dispose();
    _group.dispose();
    _password.dispose();
    super.dispose();
  }

  void _onTargetChanged(String value) {
    final parsed = parseSshTarget(
      value,
      fallbackPort: int.tryParse(_port.text.trim()) ?? 22,
    );
    if (parsed.hasExplicitPort && _port.text.trim() != '${parsed.port}') {
      _port.text = '${parsed.port}';
    }
  }

  Future<void> _generateOrCopyKey() async {
    try {
      if (!_hasKey) {
        await widget.keyService.generate();
        widget.onKeyGenerated();
        if (mounted) setState(() => _hasKey = true);
      }
      final pub = await widget.keyService.publicKeyLine();
      await Clipboard.setData(ClipboardData(text: pub));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Public key Ed25519 disalin ke clipboard.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menyiapkan SSH key: $e')),
      );
    }
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final fieldPort = int.tryParse(_port.text.trim()) ?? 22;
    final parsed = parseSshTarget(_target.text, fallbackPort: fieldPort);
    final label = _name.text.trim().isEmpty ? parsed.host : _name.text.trim();
    final group = _group.text.trim().isEmpty ? _preset : _group.text.trim();
    Navigator.of(context).pop(
      ServerProfile(
        name: label,
        host: parsed.host,
        port: parsed.port,
        username: parsed.user,
        password: _useKey ? '' : _password.text,
        useKey: _useKey,
        group: group,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hintTarget = switch (_preset) {
      'LAN' => 'root@192.168.1.20',
      'Publik' => 'ubuntu@103.165.126.46',
      _ => 'faris@100.64.12.8',
    };

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          10,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  widget.initial == null ? 'Tambah Host SSH' : 'Edit Host SSH',
                  style: context.theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  'Isi user@host & port, atau tempel langsung ssh -p 5656 user@host.',
                  style: context.theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 14),

                // Preset jaringan cepat
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'LAN', label: Text('LAN')),
                    ButtonSegment(value: 'Tailscale', label: Text('Tailscale')),
                    ButtonSegment(value: 'Publik', label: Text('Publik')),
                  ],
                  selected: {_preset},
                  onSelectionChanged: (s) {
                    setState(() {
                      _preset = s.first;
                      if (_group.text.trim().isEmpty ||
                          const {'LAN', 'Tailscale', 'Publik', 'Proxmox'}
                              .contains(_group.text.trim())) {
                        _group.text = _preset;
                      }
                    });
                  },
                  showSelectedIcon: false,
                ),
                const SizedBox(height: 14),

                // Alamat SSH + Form Port terpisah (auto-sinkron dengan -p / :port)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 7,
                      child: TextFormField(
                        controller: _target,
                        autocorrect: false,
                        keyboardType: TextInputType.url,
                        onChanged: _onTargetChanged,
                        decoration: InputDecoration(
                          labelText: 'Alamat SSH (user@host)',
                          hintText: hintTarget,
                        ),
                        validator: (v) {
                          final parsed = parseSshTarget(
                            v ?? '',
                            fallbackPort: int.tryParse(_port.text.trim()) ?? 22,
                          );
                          if (parsed.host.isEmpty) {
                            return 'Masukkan IP atau hostname';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 3,
                      child: TextFormField(
                        controller: _port,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(5),
                        ],
                        decoration: const InputDecoration(
                          labelText: 'Port',
                          hintText: '22',
                        ),
                        validator: (v) {
                          final raw = (v ?? '').trim();
                          if (raw.isEmpty) return 'Wajib';
                          final p = int.tryParse(raw);
                          if (p == null || p < 1 || p > 65535) {
                            return '1–65535';
                          }
                          return null;
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _name,
                        decoration: const InputDecoration(
                          labelText: 'Nama server',
                          hintText: 'pve-homelab',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        controller: _group,
                        decoration: const InputDecoration(
                          labelText: 'Grup',
                          hintText: 'Proxmox',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Metode autentikasi
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('Password')),
                    ButtonSegment(value: true, label: Text('SSH Key Ed25519')),
                  ],
                  selected: {_useKey},
                  onSelectionChanged: (s) => setState(() => _useKey = s.first),
                  showSelectedIcon: false,
                ),
                const SizedBox(height: 12),

                if (!_useKey)
                  TextFormField(
                    controller: _password,
                    obscureText: _obscure,
                    decoration: InputDecoration(
                      labelText: 'Password SSH',
                      suffixIcon: IconButton(
                        onPressed: () => setState(() => _obscure = !_obscure),
                        icon: Icon(
                          _obscure
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 19,
                        ),
                      ),
                    ),
                    validator: (v) =>
                        (!_useKey && (v == null || v.isEmpty))
                            ? 'Password wajib diisi'
                            : null,
                  )
                else
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: context.isDark
                          ? Palette.surfaceDarkAlt
                          : const Color(0xFFF4F4F5),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: context.border),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.vpn_key_outlined,
                          size: 18,
                          color: _hasKey ? Palette.teal : context.textSoft,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _hasKey
                                ? 'Kunci Ed25519 siap di Android Keystore'
                                : 'Belum ada kunci Ed25519 lokal',
                            style: context.theme.textTheme.bodySmall?.copyWith(
                              color: context.text,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: _generateOrCopyKey,
                          child: Text(_hasKey ? 'Salin Key' : 'Buat Key'),
                        ),
                      ],
                    ),
                  ),

                const SizedBox(height: 18),
                SizedBox(
                  height: 50,
                  child: FilledButton(
                    onPressed: _submit,
                    child: const Text('Simpan & Hubungkan'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
