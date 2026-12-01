import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../data/models.dart';
import '../services/audit_service.dart';
import '../services/nine_router_api.dart';
import '../services/opencode_api.dart';
import '../state/app_state.dart';
import '../widgets/prompt_input.dart';

const _effortLevels = ['Low', 'Medium', 'Max Effort'];

/// Membuka lembar pengaturan 9router (Base URL, API Key, tes & muat model,
/// serta switch mode ke OpenCode SSH). Bisa dipanggil dari AI Chat atau Pengaturan.
Future<bool?> showNineRouterSetupSheet(BuildContext context) async {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => const _NineRouterSetupSheet(),
  );
}

class AiChatScreen extends StatefulWidget {
  const AiChatScreen({super.key});

  @override
  State<AiChatScreen> createState() => _AiChatScreenState();
}

class _AiChatScreenState extends State<AiChatScreen> {
  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();

  List<ChatSession> _sessions = [];
  String _sessionId = '';
  List<ChatMessage> _messages = [];

  List<AiModel> _models = [];
  String _selectedModel = '';
  int _effortIndex = 1;
  final List<ChatAttachment> _attachments = [];

  bool _loadingModels = false;
  bool _busy = false;
  String? _error;
  AiCancelToken? _cancelToken;
  OpenCodeApi? _opencode;
  String? _opencodeSessionId;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _cancelToken?.cancel();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  String _storeKey(AppState state) => state.serverKey ?? 'local_ai';

  Future<void> _init() async {
    final state = context.read<AppState>();
    final cfg = state.nineRouter;
    _selectedModel = cfg.selectedModel;
    if (cfg.cachedModels.isNotEmpty) {
      _models = cfg.cachedModels
          .map((id) => AiModel(id: id, providerID: '9router', name: id))
          .toList();
    }

    try {
      final loaded = await state.store.loadChatSessions(_storeKey(state));
      if (!mounted) return;
      setState(() {
        _sessions = loaded;
        if (loaded.isNotEmpty) {
          _sessionId = loaded.first.id;
          _messages = List<ChatMessage>.from(loaded.first.messages);
        } else {
          _startNewSessionState();
        }
      });
    } catch (_) {
      if (mounted) setState(_startNewSessionState);
    }

    await _refreshModels(silent: true);
  }

  void _startNewSessionState() {
    _sessionId = 's_${DateTime.now().millisecondsSinceEpoch}';
    _messages = [];
    _opencodeSessionId = null;
    _error = null;
  }

  Future<void> _persistCurrentSession() async {
    if (_messages.isEmpty) return;
    final state = context.read<AppState>();
    final firstUser = _messages.firstWhere(
      (m) => m.isUser,
      orElse: () => _messages.first,
    );
    final rawTitle = firstUser.text.replaceAll('\n', ' ').trim();
    final title = rawTitle.isEmpty
        ? 'Obrolan baru'
        : (rawTitle.length > 44 ? '${rawTitle.substring(0, 44)}…' : rawTitle);
    final session = ChatSession(
      id: _sessionId,
      title: title,
      modelKey: _selectedModel,
      updated: DateTime.now(),
      messages: List<ChatMessage>.from(_messages),
    );
    final next = [
      session,
      ..._sessions.where((s) => s.id != _sessionId),
    ].take(25).toList();
    _sessions = next;
    try {
      await state.store.saveChatSessions(_storeKey(state), next);
    } catch (_) {}
  }

  Future<void> _refreshModels({bool silent = false}) async {
    final state = context.read<AppState>();
    final cfg = state.nineRouter;

    if (cfg.mode == AiBackendMode.nineRouter) {
      if (!cfg.isConfigured) {
        if (mounted) {
          setState(() {
            _models = [];
            _selectedModel = '';
            _loadingModels = false;
          });
        }
        return;
      }
      if (mounted) setState(() => _loadingModels = true);
      try {
        final fetched = await NineRouterApi.fetchModels(
          baseUrl: cfg.baseUrl,
          apiKey: cfg.apiKey,
        );
        if (!mounted) return;
        final ids = fetched.map((m) => m.id).toList();
        var active = _selectedModel.isNotEmpty && ids.contains(_selectedModel)
            ? _selectedModel
            : (cfg.selectedModel.isNotEmpty && ids.contains(cfg.selectedModel)
                ? cfg.selectedModel
                : (ids.isNotEmpty ? ids.first : ''));
        setState(() {
          _models = fetched;
          _selectedModel = active;
          _loadingModels = false;
          _error = null;
        });
        await state.setNineRouterConfig(
          cfg.copyWith(selectedModel: active, cachedModels: ids),
        );
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _loadingModels = false;
          if (!silent) _error = 'Gagal memuat model 9router: $e';
        });
      }
      return;
    }

    // Mode OpenCode SSH
    if (!state.isConnected) {
      if (mounted) {
        setState(() {
          _loadingModels = false;
          if (!silent) _error = 'Hubungkan SSH terlebih dahulu untuk mode OpenCode.';
        });
      }
      return;
    }
    if (mounted) setState(() => _loadingModels = true);
    try {
      _opencode ??= OpenCodeApi(state.ssh, reconnect: state.reconnect);
      final fetched = await _opencode!.models();
      if (!mounted) return;
      final active = fetched.any((m) => m.key == _selectedModel)
          ? _selectedModel
          : (fetched.isNotEmpty ? fetched.first.key : '');
      setState(() {
        _models = fetched;
        _selectedModel = active;
        _loadingModels = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingModels = false;
        if (!silent) _error = 'Gagal memuat model OpenCode: $e';
      });
    }
  }

  String get _activeModelLabel {
    if (_loadingModels && _selectedModel.isEmpty) return 'Memuat model…';
    if (_selectedModel.isEmpty) return 'Pilih model';
    final hit = _models.where((m) => m.id == _selectedModel || m.key == _selectedModel);
    if (hit.isNotEmpty) {
      final raw = hit.first.name;
      return raw.contains('/') ? raw.split('/').last : raw;
    }
    return _selectedModel.contains('/')
        ? _selectedModel.split('/').last
        : _selectedModel;
  }

  Future<void> _openSetup() async {
    final saved = await showNineRouterSetupSheet(context);
    if (saved == true && mounted) {
      await _refreshModels(silent: false);
    }
  }

  Future<void> _pickAttachment() async {
    try {
      final res = await FilePicker.pickFiles(
        allowMultiple: true,
        type: FileType.any,
      );
      if (res == null || res.files.isEmpty || !mounted) return;
      final room = (6 - _attachments.length).clamp(0, 6);
      for (final f in res.files.take(room)) {
        final path = f.path;
        if (path == null || path.isEmpty) continue;
        final ext = (f.extension ?? '').toLowerCase();
        final isImg = const {'png', 'jpg', 'jpeg', 'webp', 'gif'}.contains(ext);
        final mime = switch (ext) {
          'png' => 'image/png',
          'webp' => 'image/webp',
          'gif' => 'image/gif',
          'jpg' || 'jpeg' => 'image/jpeg',
          _ => 'application/octet-stream',
        };
        _attachments.add(ChatAttachment(
          id: '${f.name}_${DateTime.now().microsecondsSinceEpoch}',
          name: f.name,
          path: path,
          isImage: isImg,
          mimeType: mime,
          sizeBytes: f.size,
        ));
      }
      setState(() {});
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memilih lampiran: $e')),
        );
      }
    }
  }

  Future<void> _openModelPicker() async {
    final state = context.read<AppState>();
    final cfg = state.nineRouter;
    if (cfg.mode == AiBackendMode.nineRouter && !cfg.isConfigured) {
      await _openSetup();
      return;
    }

    final queryCtrl = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final q = queryCtrl.text.trim().toLowerCase();
          final filtered = q.isEmpty
              ? _models
              : _models
                  .where((m) =>
                      m.id.toLowerCase().contains(q) ||
                      m.name.toLowerCase().contains(q) ||
                      m.providerID.toLowerCase().contains(q))
                  .toList();

          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                18,
                8,
                18,
                16 + MediaQuery.viewInsetsOf(ctx).bottom,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(ctx).height * 0.68,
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
                              Text(
                                'Pilih Model',
                                style: ctx.theme.textTheme.titleMedium,
                              ),
                              Text(
                                cfg.mode == AiBackendMode.nineRouter
                                    ? NineRouterApi.normalizeBaseUrl(cfg.baseUrl)
                                    : 'OpenCode SSH',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: ctx.theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Muat ulang model',
                          onPressed: () async {
                            Navigator.of(ctx).pop();
                            await _refreshModels(silent: false);
                          },
                          icon: const Icon(Icons.refresh_rounded, size: 20),
                        ),
                        IconButton(
                          tooltip: 'Atur 9router',
                          onPressed: () {
                            Navigator.of(ctx).pop();
                            _openSetup();
                          },
                          icon: const Icon(Icons.tune_rounded, size: 20),
                        ),
                      ],
                    ),
                    if (_models.length > 5) ...[
                      const SizedBox(height: 10),
                      TextField(
                        controller: queryCtrl,
                        onChanged: (_) => setSheetState(() {}),
                        decoration: const InputDecoration(
                          hintText: 'Cari model...',
                          prefixIcon: Icon(Icons.search_rounded, size: 18),
                          isDense: true,
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    if (filtered.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 28),
                        child: Center(
                          child: Text(
                            _loadingModels
                                ? 'Memuat daftar model…'
                                : 'Belum ada model ditemukan. Cek Base URL / API Key 9router.',
                            textAlign: TextAlign.center,
                            style: ctx.theme.textTheme.bodySmall,
                          ),
                        ),
                      )
                    else
                      Flexible(
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) => Divider(
                            height: 1,
                            color: ctx.border,
                          ),
                          itemBuilder: (_, i) {
                            final m = filtered[i];
                            final idValue = cfg.mode == AiBackendMode.nineRouter
                                ? m.id
                                : m.key;
                            final selected = idValue == _selectedModel;
                            return ListTile(
                              dense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 2,
                              ),
                              title: Text(
                                m.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: selected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: ctx.text,
                                ),
                              ),
                              subtitle: m.providerID.isNotEmpty &&
                                      m.providerID != '9router'
                                  ? Text(
                                      m.providerID,
                                      style: ctx.theme.textTheme.bodySmall,
                                    )
                                  : null,
                              trailing: selected
                                  ? Icon(
                                      Icons.check_rounded,
                                      size: 18,
                                      color: ctx.text,
                                    )
                                  : null,
                              onTap: () async {
                                setState(() => _selectedModel = idValue);
                                if (cfg.mode == AiBackendMode.nineRouter) {
                                  await state.setNineRouterConfig(
                                    cfg.copyWith(selectedModel: idValue),
                                  );
                                }
                                if (ctx.mounted) Navigator.of(ctx).pop();
                              },
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
    queryCtrl.dispose();
  }

  void _openHistorySheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Riwayat Obrolan', style: ctx.theme.textTheme.titleMedium),
              const SizedBox(height: 10),
              if (_sessions.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: Text(
                      'Belum ada riwayat percakapan.',
                      style: ctx.theme.textTheme.bodySmall,
                    ),
                  ),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 360),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: _sessions.length,
                    separatorBuilder: (_, __) => Divider(
                      height: 1,
                      color: ctx.border,
                    ),
                    itemBuilder: (_, i) {
                      final s = _sessions[i];
                      final active = s.id == _sessionId;
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          s.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight:
                                active ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                        subtitle: Text(
                          '${s.messages.length} pesan',
                          style: ctx.theme.textTheme.bodySmall,
                        ),
                        trailing: IconButton(
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            size: 18,
                            color: ctx.textSoft,
                          ),
                          onPressed: () async {
                            final state = context.read<AppState>();
                            setState(() {
                              _sessions.removeWhere((e) => e.id == s.id);
                              if (_sessionId == s.id) _startNewSessionState();
                            });
                            await state.store
                                .saveChatSessions(_storeKey(state), _sessions);
                            if (ctx.mounted) Navigator.of(ctx).pop();
                          },
                        ),
                        onTap: () {
                          setState(() {
                            _sessionId = s.id;
                            _messages = List<ChatMessage>.from(s.messages);
                            _error = null;
                          });
                          Navigator.of(ctx).pop();
                        },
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

  void _stopGeneration() {
    _cancelToken?.cancel();
    _cancelToken = null;
    _opencode?.interrupt();
    if (mounted) setState(() => _busy = false);
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if ((text.isEmpty && _attachments.isEmpty) || _busy) return;

    final state = context.read<AppState>();
    final cfg = state.nineRouter;

    if (cfg.mode == AiBackendMode.nineRouter && !cfg.isConfigured) {
      await _openSetup();
      return;
    }
    if (_selectedModel.isEmpty) {
      await _refreshModels(silent: false);
      if (_selectedModel.isEmpty) {
        if (mounted) {
          setState(() => _error = 'Pilih model terlebih dahulu sebelum mengirim.');
        }
        return;
      }
    }

    final pendingAtts = List<ChatAttachment>.from(_attachments);
    final displayText = text.isEmpty
        ? pendingAtts.map((a) => '[Lampiran: ${a.name}]').join(', ')
        : (pendingAtts.isEmpty
            ? text
            : '$text\n\n${pendingAtts.map((a) => '• ${a.name}').join('\n')}');

    final userEntry = ChatMessage(
      isUser: true,
      text: displayText,
      time: DateTime.now(),
    );
    final assistantEntry = ChatMessage(
      isUser: false,
      text: '',
      time: DateTime.now(),
      model: _selectedModel,
    );

    _input.clear();
    setState(() {
      _attachments.clear();
      _error = null;
      _busy = true;
      _messages = [..._messages, userEntry, assistantEntry];
    });
    _scrollToBottom();

    if (cfg.mode == AiBackendMode.nineRouter) {
      await _sendViaNineRouter(
        state: state,
        cfg: cfg,
        rawPrompt: text,
        attachments: pendingAtts,
      );
    } else {
      await _sendViaOpenCode(state: state, prompt: text);
    }

    await _persistCurrentSession();
  }

  Future<void> _sendViaNineRouter({
    required AppState state,
    required NineRouterConfig cfg,
    required String rawPrompt,
    required List<ChatAttachment> attachments,
  }) async {
    final token = AiCancelToken();
    _cancelToken = token;

    final systemPrompt = StringBuffer(
      'Kamu adalah asisten manajemen server Linux, VPS, dan Proxmox yang ringkas, '
      'akurat, dan jelas di aplikasi Kantong Momo. Jawab dalam bahasa yang sama '
      'dengan pengguna. Jika menyarankan perintah shell, tuliskan di dalam blok '
      'kode ```bash ... ``` agar pengguna dapat meninjaunya sebelum dijalankan.',
    );
    if (state.isConnected && state.profile != null) {
      systemPrompt.write(
        ' Server aktif saat ini: ${state.profile!.username}@${state.profile!.host}.',
      );
    }

    final historyMessages = <Map<String, dynamic>>[
      {'role': 'system', 'content': systemPrompt.toString()},
    ];
    // Ambil hingga 16 pesan sebelumnya (kecuali 2 entry baru di akhir).
    final priorCount = (_messages.length - 2).clamp(0, _messages.length);
    final startIdx = (priorCount - 16).clamp(0, priorCount);
    for (var i = startIdx; i < priorCount; i++) {
      final m = _messages[i];
      if (m.text.trim().isEmpty) continue;
      historyMessages.add({
        'role': m.isUser ? 'user' : 'assistant',
        'content': m.text,
      });
    }

    try {
      final userContent =
          await NineRouterApi.buildUserContent(rawPrompt, attachments);
      historyMessages.add({'role': 'user', 'content': userContent});

      final reply = await NineRouterApi.sendChat(
        baseUrl: cfg.baseUrl,
        apiKey: cfg.apiKey,
        model: _selectedModel,
        messages: historyMessages,
        effort: _effortLevels[_effortIndex],
        cancelToken: token,
        onDelta: (_, full) {
          if (!mounted || token.isCancelled) return;
          setState(() {
            _messages[_messages.length - 1] = ChatMessage(
              isUser: false,
              text: full,
              time: DateTime.now(),
              model: _selectedModel,
            );
          });
          _scrollToBottom();
        },
      );

      if (!mounted) return;
      if (_messages.isNotEmpty && _messages.last.text.isEmpty && reply.isNotEmpty) {
        setState(() {
          _messages[_messages.length - 1] = ChatMessage(
            isUser: false,
            text: reply,
            time: DateTime.now(),
            model: _selectedModel,
          );
        });
      }
      setState(() => _busy = false);
    } catch (e) {
      if (!mounted) return;
      if (token.isCancelled) {
        setState(() => _busy = false);
        return;
      }
      setState(() {
        if (_messages.isNotEmpty && _messages.last.text.isEmpty) {
          _messages.removeLast();
        }
        _busy = false;
        _error = 'Gagal menerima jawaban 9router: $e';
      });
    } finally {
      if (_cancelToken == token) _cancelToken = null;
    }
  }

  Future<void> _sendViaOpenCode({
    required AppState state,
    required String prompt,
  }) async {
    try {
      _opencode ??= OpenCodeApi(state.ssh, reconnect: state.reconnect);
      final chosen = _models.where((m) => m.key == _selectedModel).firstOrNull;
      if (chosen == null) {
        throw StateError('Model OpenCode belum dipilih.');
      }
      final res = await _opencode!.chat(
        text: prompt,
        model: chosen,
        sessionId: _opencodeSessionId,
        onProgress: (partial) {
          if (!mounted) return;
          setState(() {
            _messages[_messages.length - 1] = ChatMessage(
              isUser: false,
              text: partial,
              time: DateTime.now(),
              model: _selectedModel,
            );
          });
          _scrollToBottom();
        },
      );
      _opencodeSessionId = res.sessionId;
      if (!mounted) return;
      setState(() {
        _messages[_messages.length - 1] = ChatMessage(
          isUser: false,
          text: res.text,
          time: DateTime.now(),
          model: _selectedModel,
        );
        _busy = false;
      });
      _scrollToBottom();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (_messages.isNotEmpty && _messages.last.text.isEmpty) {
          _messages.removeLast();
        }
        _busy = false;
        _error = 'Gagal menghubungi OpenCode SSH: $e';
      });
    }
  }

  Future<void> _runCommandOnServer(String command) async {
    final state = context.read<AppState>();
    if (!state.isConnected) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tidak ada koneksi SSH aktif.')),
      );
      return;
    }

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Jalankan di server?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Perintah berikut akan dijalankan lewat SSH di ${state.profile?.host ?? 'server'}:',
              style: ctx.theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: ctx.isDark ? Palette.surfaceDarkAlt : const Color(0xFFF4F4F5),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: ctx.border),
              ),
              child: SelectableText(
                command,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Jalankan'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    try {
      final out = await state.ssh.run(command);
      AuditService.instance.log(
        'AI Shell Command',
        command,
        server: state.serverKey,
        risk: 'warning',
      );
      if (!mounted) return;
      final trimmed = out.trim().isEmpty ? '(selesai tanpa output)' : out.trim();
      setState(() {
        _messages = [
          ..._messages,
          ChatMessage(
            isUser: false,
            text: '**Output SSH:**\n```text\n$trimmed\n```',
            time: DateTime.now(),
          ),
        ];
      });
      _scrollToBottom();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menjalankan perintah: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final cfg = state.nineRouter;
    final isNineRouter = cfg.mode == AiBackendMode.nineRouter;
    final subtitle = isNineRouter
        ? (cfg.isConfigured
            ? '9router · ${_models.length} model'
            : '9router belum diatur')
        : 'OpenCode SSH';

    return Scaffold(
      body: Column(
        children: [
          // Header minimalis bersih
          Container(
            padding: const EdgeInsets.fromLTRB(20, 12, 12, 10),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: context.border)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Asisten AI',
                        style: context.theme.textTheme.titleLarge,
                      ),
                      const SizedBox(height: 1),
                      Text(
                        subtitle,
                        style: context.theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Obrolan baru',
                  onPressed: _busy
                      ? null
                      : () => setState(_startNewSessionState),
                  icon: Icon(Icons.add_rounded, size: 21, color: context.text),
                ),
                IconButton(
                  tooltip: 'Riwayat',
                  onPressed: _openHistorySheet,
                  icon: Icon(Icons.history_rounded, size: 20, color: context.text),
                ),
                IconButton(
                  tooltip: 'Setup 9router',
                  onPressed: _openSetup,
                  icon: Icon(Icons.tune_rounded, size: 20, color: context.text),
                ),
              ],
            ),
          ),

          // Error bar tipis jika ada kegagalan
          if (_error != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              decoration: BoxDecoration(
                color: Palette.crimson.withValues(alpha: 0.08),
                border: Border(bottom: BorderSide(color: context.border)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _error!,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Palette.crimson,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () => setState(() => _error = null),
                    child: const Icon(
                      Icons.close_rounded,
                      size: 16,
                      color: Palette.crimson,
                    ),
                  ),
                ],
              ),
            ),

          // Daftar pesan / empty state tenang
          Expanded(
            child: _messages.isEmpty
                ? _buildEmptyState(context, cfg)
                : ListView.separated(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
                    itemCount: _messages.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 18),
                    itemBuilder: (ctx, i) {
                      final entry = _messages[i];
                      final isStreamingLast =
                          _busy && i == _messages.length - 1 && !entry.isUser;
                      return _MessageItem(
                        entry: entry,
                        streaming: isStreamingLast,
                        canRunShell: state.isConnected,
                        onRunCommand: _runCommandOnServer,
                      );
                    },
                  ),
          ),

          // PromptInput morphing baru
          PromptInput(
            controller: _input,
            selectedModelLabel: _activeModelLabel,
            effort: _effortLevels[_effortIndex],
            attachments: _attachments,
            busy: _busy,
            placeholder: 'Tanya apa saja...',
            onSubmit: _send,
            onStop: _stopGeneration,
            onPickModel: _openModelPicker,
            onCycleEffort: () => setState(
              () => _effortIndex = (_effortIndex + 1) % _effortLevels.length,
            ),
            onPickAttachment: _pickAttachment,
            onRemoveAttachment: (id) => setState(
              () => _attachments.removeWhere((a) => a.id == id),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context, NineRouterConfig cfg) {
    final needsSetup =
        cfg.mode == AiBackendMode.nineRouter && !cfg.isConfigured;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              needsSetup ? 'Hubungkan 9router' : 'Ada yang bisa dibantu?',
              textAlign: TextAlign.center,
              style: context.theme.textTheme.headlineMedium?.copyWith(
                fontSize: 21,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              needsSetup
                  ? 'Masukkan Base URL & API Key 9router Anda untuk memuat daftar model secara otomatis.'
                  : 'Model dan level penalaran bisa diganti langsung dari kolom input di bawah.',
              textAlign: TextAlign.center,
              style: context.theme.textTheme.bodySmall?.copyWith(height: 1.5),
            ),
            if (needsSetup) ...[
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _openSetup,
                child: const Text('Atur 9router'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MessageItem extends StatelessWidget {
  const _MessageItem({
    required this.entry,
    required this.streaming,
    required this.canRunShell,
    required this.onRunCommand,
  });

  final ChatMessage entry;
  final bool streaming;
  final bool canRunShell;
  final ValueChanged<String> onRunCommand;

  @override
  Widget build(BuildContext context) {
    final isUser = entry.isUser;
    if (isUser) {
      return Align(
        alignment: Alignment.centerRight,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width * 0.80,
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: context.isDark ? Palette.surfaceDarkAlt : Palette.ink,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(18),
                topRight: Radius.circular(18),
                bottomLeft: Radius.circular(18),
                bottomRight: Radius.circular(6),
              ),
            ),
            child: SelectableText(
              entry.text,
              style: const TextStyle(
                fontSize: 13.8,
                height: 1.48,
                color: Color(0xFFFAFAFA),
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
      );
    }

    // Editorial clean assistant prose (tanpa kotak bubble berat)
    if (entry.text.isEmpty && streaming) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                strokeWidth: 1.8,
                color: context.textSoft,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              'Menyusun jawaban…',
              style: context.theme.textTheme.bodySmall,
            ),
          ],
        ),
      );
    }

    final segments = _parseMarkdownSegments(entry.text);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < segments.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          if (segments[i].isCode)
            _MinimalCodeBlock(
              code: segments[i].content,
              language: segments[i].language,
              canRunShell: canRunShell,
              onRunCommand: onRunCommand,
            )
          else
            SelectableText.rich(
              TextSpan(
                children: _inlineMarkdown(
                  segments[i].content,
                  TextStyle(
                    fontSize: 14,
                    height: 1.56,
                    color: context.text,
                    fontWeight: FontWeight.w500,
                  ),
                  dark: context.isDark,
                ),
              ),
            ),
        ],
        if (!streaming && entry.text.trim().isNotEmpty) ...[
          const SizedBox(height: 6),
          GestureDetector(
            onTap: () {
              Clipboard.setData(ClipboardData(text: entry.text));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Jawaban disalin.'),
                  duration: Duration(seconds: 1),
                ),
              );
            },
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.copy_rounded, size: 13, color: context.textSoft),
                const SizedBox(width: 4),
                Text(
                  'Salin',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: context.textSoft,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _MdSegment {
  final bool isCode;
  final String content;
  final String language;

  const _MdSegment({
    required this.isCode,
    required this.content,
    this.language = '',
  });
}

List<_MdSegment> _parseMarkdownSegments(String text) {
  final out = <_MdSegment>[];
  final re = RegExp(r'```([a-zA-Z0-9_-]*)\n([\s\S]*?)```');
  var cursor = 0;
  for (final m in re.allMatches(text)) {
    if (m.start > cursor) {
      final prose = text.substring(cursor, m.start).trim();
      if (prose.isNotEmpty) out.add(_MdSegment(isCode: false, content: prose));
    }
    out.add(_MdSegment(
      isCode: true,
      language: (m.group(1) ?? '').trim(),
      content: (m.group(2) ?? '').trimRight(),
    ));
    cursor = m.end;
  }
  if (cursor < text.length) {
    final tail = text.substring(cursor).trim();
    if (tail.isNotEmpty) out.add(_MdSegment(isCode: false, content: tail));
  }
  if (out.isEmpty) out.add(_MdSegment(isCode: false, content: text));
  return out;
}

List<InlineSpan> _inlineMarkdown(
  String text,
  TextStyle base, {
  required bool dark,
}) {
  final spans = <InlineSpan>[];
  final re = RegExp(r'(\*\*[^*]+\*\*|`[^`]+`|\*[^*\n]+\*)');
  var cursor = 0;
  for (final m in re.allMatches(text)) {
    if (m.start > cursor) {
      spans.add(TextSpan(text: text.substring(cursor, m.start), style: base));
    }
    final tok = m.group(0)!;
    if (tok.startsWith('**')) {
      spans.add(TextSpan(
        text: tok.substring(2, tok.length - 2),
        style: base.copyWith(fontWeight: FontWeight.w700),
      ));
    } else if (tok.startsWith('`')) {
      spans.add(TextSpan(
        text: tok.substring(1, tok.length - 1),
        style: base.copyWith(
          fontFamily: 'monospace',
          fontSize: 12.5,
          backgroundColor:
              dark ? Palette.surfaceDarkAlt : const Color(0xFFE4E4E7),
        ),
      ));
    } else {
      spans.add(TextSpan(
        text: tok.substring(1, tok.length - 1),
        style: base.copyWith(fontStyle: FontStyle.italic),
      ));
    }
    cursor = m.end;
  }
  if (cursor < text.length) {
    spans.add(TextSpan(text: text.substring(cursor), style: base));
  }
  return spans;
}

class _MinimalCodeBlock extends StatelessWidget {
  const _MinimalCodeBlock({
    required this.code,
    required this.language,
    required this.canRunShell,
    required this.onRunCommand,
  });

  final String code;
  final String language;
  final bool canRunShell;
  final ValueChanged<String> onRunCommand;

  bool get _isShell => const {'bash', 'sh', 'shell', 'zsh'}.contains(
        language.toLowerCase(),
      );

  @override
  Widget build(BuildContext context) {
    final bg = context.isDark ? Palette.surfaceDark : const Color(0xFFF4F4F5);
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 7, 8, 7),
            child: Row(
              children: [
                Text(
                  language.isEmpty ? 'code' : language,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: context.textSoft,
                  ),
                ),
                const Spacer(),
                if (canRunShell && _isShell) ...[
                  GestureDetector(
                    onTap: () => onRunCommand(code),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text(
                        'Jalankan',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Palette.tealDeep,
                        ),
                      ),
                    ),
                  ),
                ],
                GestureDetector(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: code));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Kode disalin.'),
                        duration: Duration(seconds: 1),
                      ),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Text(
                      'Salin',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: context.textSoft,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: context.border),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.all(12),
            child: SelectableText(
              code,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 12,
                height: 1.5,
                color: context.text,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NineRouterSetupSheet extends StatefulWidget {
  const _NineRouterSetupSheet();

  @override
  State<_NineRouterSetupSheet> createState() => _NineRouterSetupSheetState();
}

class _NineRouterSetupSheetState extends State<_NineRouterSetupSheet> {
  late final TextEditingController _baseUrl;
  late final TextEditingController _apiKey;
  late AiBackendMode _mode;
  bool _obscureKey = true;
  bool _testing = false;
  String? _statusMessage;
  bool _statusOk = false;
  List<String> _fetchedIds = [];

  @override
  void initState() {
    super.initState();
    final cfg = context.read<AppState>().nineRouter;
    _mode = cfg.mode;
    _baseUrl = TextEditingController(text: cfg.baseUrl);
    _apiKey = TextEditingController(text: cfg.apiKey);
    _fetchedIds = List<String>.from(cfg.cachedModels);
  }

  @override
  void dispose() {
    _baseUrl.dispose();
    _apiKey.dispose();
    super.dispose();
  }

  Future<void> _testAndLoadModels() async {
    final url = _baseUrl.text.trim();
    if (url.isEmpty) {
      setState(() {
        _statusOk = false;
        _statusMessage = 'Isi Base URL 9router terlebih dahulu.';
      });
      return;
    }
    setState(() {
      _testing = true;
      _statusMessage = null;
    });
    try {
      final models = await NineRouterApi.fetchModels(
        baseUrl: url,
        apiKey: _apiKey.text.trim(),
      );
      if (!mounted) return;
      setState(() {
        _testing = false;
        _statusOk = true;
        _fetchedIds = models.map((m) => m.id).toList();
        _statusMessage = 'Terhubung · ${models.length} model dimuat dari 9router.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _testing = false;
        _statusOk = false;
        _statusMessage = 'Gagal terhubung: $e';
      });
    }
  }

  Future<void> _save() async {
    final state = context.read<AppState>();
    final prev = state.nineRouter;
    final cleanUrl = NineRouterApi.normalizeBaseUrl(_baseUrl.text);
    final selected = _fetchedIds.contains(prev.selectedModel)
        ? prev.selectedModel
        : (_fetchedIds.isNotEmpty ? _fetchedIds.first : prev.selectedModel);

    await state.setNineRouterConfig(
      NineRouterConfig(
        mode: _mode,
        baseUrl: cleanUrl,
        apiKey: _apiKey.text.trim(),
        selectedModel: selected,
        cachedModels: _fetchedIds,
      ),
    );
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          10,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Konfigurasi AI', style: context.theme.textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                'Atur endpoint 9router (OpenAI-compatible) atau gunakan OpenCode via SSH.',
                style: context.theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 16),

              // Switch mode minimalis
              SegmentedButton<AiBackendMode>(
                segments: const [
                  ButtonSegment(
                    value: AiBackendMode.nineRouter,
                    label: Text('9router API'),
                  ),
                  ButtonSegment(
                    value: AiBackendMode.opencode,
                    label: Text('OpenCode SSH'),
                  ),
                ],
                selected: {_mode},
                onSelectionChanged: (s) => setState(() => _mode = s.first),
                showSelectedIcon: false,
              ),
              const SizedBox(height: 16),

              if (_mode == AiBackendMode.nineRouter) ...[
                TextField(
                  controller: _baseUrl,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    labelText: 'Base URL 9router',
                    hintText: 'http://100.x.x.x:20128/v1 atau https://.../v1',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _apiKey,
                  obscureText: _obscureKey,
                  decoration: InputDecoration(
                    labelText: 'API Key',
                    hintText: 'sk-...',
                    suffixIcon: IconButton(
                      onPressed: () =>
                          setState(() => _obscureKey = !_obscureKey),
                      icon: Icon(
                        _obscureKey
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 19,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                if (_statusMessage != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      _statusMessage!,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _statusOk ? Palette.tealDeep : Palette.crimson,
                      ),
                    ),
                  ),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _testing ? null : _testAndLoadModels,
                        child: Text(
                          _testing ? 'Menguji…' : 'Tes & Muat Model',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: _save,
                        child: const Text('Simpan'),
                      ),
                    ),
                  ],
                ),
              ] else ...[
                Text(
                  'Mode OpenCode menggunakan CLI opencode langsung melalui koneksi SSH server yang aktif.',
                  style: context.theme.textTheme.bodySmall?.copyWith(height: 1.5),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _save,
                    child: const Text('Gunakan OpenCode SSH'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
