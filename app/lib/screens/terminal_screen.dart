import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../state/app_state.dart';

const _snippets = [
  'htop',
  'uptime',
  'df -h',
  'free -h',
  'ss -tulpn',
  'docker ps',
  'journalctl -p err -n 30',
];

/// Terminal SSH bergaya konsol penuh Ghostty/Termius:
/// - Latar gelap solid `#0F0F12` seragam dari atas ke bawah.
/// - Bar tombol ekstra & kolom perintah terlindung `SafeArea(top: false, bottom: true)`
///   sehingga tidak pernah tertutup tombol navigasi sistem Android.
class TerminalScreen extends StatefulWidget {
  const TerminalScreen({super.key, this.initialCommand});

  final String? initialCommand;

  @override
  State<TerminalScreen> createState() => _TerminalScreenState();
}

class _TerminalScreenState extends State<TerminalScreen> {
  static const _fontKey = 'terminal_font_size';
  static const _consoleBg = Color(0xFF0F0F12);
  static const _consoleSurface = Color(0xFF16161B);
  static const _consoleKey = Color(0xFF1F1F26);
  static const _consoleBorder = Color(0xFF282830);
  static const _consoleFg = Color(0xFFFAFAFA);
  static const _consoleMuted = Color(0xFF8E8E98);

  WebViewController? _controller;
  SSHSession? _shell;
  StreamSubscription<Uint8List>? _stdout;
  StreamSubscription<Uint8List>? _stderr;
  final _input = TextEditingController();
  final _inputFocus = FocusNode();
  bool _ready = false;
  bool _connecting = false;
  bool _ctrl = false;
  bool _alt = false;
  bool _showKeys = true;
  bool _showSnippets = false;
  double _fontSize = 12;
  String _selection = '';
  String? _error;
  bool _initialSent = false;

  @override
  void initState() {
    super.initState();
    _restoreFont();
    _prepare();
  }

  Future<void> _restoreFont() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getDouble(_fontKey);
    if (saved != null && mounted) setState(() => _fontSize = saved);
  }

  Future<void> _prepare() async {
    final controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(_consoleBg)
      ..addJavaScriptChannel(
        'Flutter',
        onMessageReceived: (message) => _onBridge(message.message),
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) => _startShell(),
          onWebResourceError: (error) {
            if (mounted) {
              setState(() => _error = 'WebView: ${error.description}');
            }
          },
        ),
      )
      ..loadFlutterAsset('assets/web/terminal.html');
    if (!mounted) return;
    setState(() => _controller = controller);
  }

  Future<void> _startShell() async {
    if (_shell != null || _connecting) return;
    setState(() {
      _connecting = true;
      _error = null;
    });
    try {
      final shell = await context.read<AppState>().ssh.openShell(
            pty: const SSHPtyConfig(width: 80, height: 24),
          );
      _shell = shell;
      _stdout = shell.stdout.listen(_forward);
      _stderr = shell.stderr.listen(_forward);
      if (!mounted) return;
      setState(() {
        _ready = true;
        _connecting = false;
      });
      _applyFont();
      _sendInitial();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Gagal membuka shell: $e';
        _connecting = false;
      });
    }
  }

  void _sendInitial() {
    final command = widget.initialCommand?.trim();
    if (_initialSent || command == null || command.isEmpty) return;
    _initialSent = true;
    Future<void>.delayed(const Duration(milliseconds: 600), () {
      if (!mounted || !_ready) return;
      _sendLine(command);
    });
  }

  void _forward(Uint8List bytes) {
    final encoded = base64Encode(bytes);
    _controller?.runJavaScript('window.termWrite("$encoded")');
  }

  void _onBridge(String message) {
    if (message.startsWith('D:')) {
      final bytes = base64Decode(message.substring(2));
      _shell?.write(bytes);
    } else if (message.startsWith('R:')) {
      final match = RegExp(r'^R:(\d+)x(\d+)$').firstMatch(message);
      if (match != null) {
        final cols = int.tryParse(match.group(1)!) ?? 80;
        final rows = int.tryParse(match.group(2)!) ?? 24;
        _shell?.resizeTerminal(cols, rows);
      }
    } else if (message.startsWith('S:')) {
      _selection = utf8.decode(
        base64Decode(message.substring(2)),
        allowMalformed: true,
      );
    }
  }

  String _withModifiers(String text) {
    if (text.isEmpty) return text;
    var value = text;
    if (_ctrl) {
      final upper = value.toUpperCase();
      final code = upper.codeUnitAt(0);
      if (code >= 64 && code <= 95) {
        value = String.fromCharCode(code & 0x1f) + value.substring(1);
      }
    }
    if (_alt) value = '\x1b$value';
    if (_ctrl || _alt) {
      _ctrl = false;
      _alt = false;
      if (mounted) setState(() {});
    }
    return value;
  }

  void _write(String text) {
    if (_shell == null) return;
    _shell!.write(Uint8List.fromList(utf8.encode(_withModifiers(text))));
  }

  void _sendLine(String line) {
    final command = line.trim();
    if (command.isEmpty || _shell == null) return;
    _ctrl = false;
    _alt = false;
    _shell!.write(Uint8List.fromList(utf8.encode('$command\r')));
    setState(() {});
  }

  void _sendText() {
    final command = _input.text;
    if (_shell == null) return;
    if (command.isEmpty) {
      _shell!.write(Uint8List.fromList(utf8.encode('\r')));
      return;
    }
    final ctrl = _ctrl;
    final alt = _alt;
    _ctrl = false;
    _alt = false;
    _shell!.write(Uint8List.fromList(utf8.encode('$command\r')));
    if (ctrl || alt) {
      _ctrl = ctrl;
      _alt = alt;
    }
    _input.clear();
    setState(() {});
  }

  void _sendKey(String sequence) {
    if (_shell == null) return;
    HapticFeedback.selectionClick();
    _shell!.write(Uint8List.fromList(utf8.encode(sequence)));
  }

  Future<void> _copySelection() async {
    var selected = _selection;
    if (selected.isEmpty && _controller != null) {
      try {
        final raw = await _controller!
            .runJavaScriptReturningResult('window.termSelection()');
        selected = raw.toString().replaceAll(RegExp(r'^"|"$'), '');
      } catch (_) {}
    }
    if (selected.trim().isEmpty) {
      _toast(L10n.t('term.noSelection'));
      return;
    }
    await Clipboard.setData(ClipboardData(text: selected));
    _toast(L10n.t('term.copied'));
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData('text/plain');
    final text = data?.text;
    if (text == null || text.isEmpty) return;
    _write(text);
  }

  Future<void> _pickFontSize() async {
    var value = _fontSize;
    final result = await showModalBottomSheet<double>(
      context: context,
      backgroundColor: _consoleSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  L10n.t('term.font'),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: _consoleFg,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Text('A',
                        style: TextStyle(fontSize: 12, color: _consoleMuted)),
                    Expanded(
                      child: Slider(
                        value: value,
                        min: 9,
                        max: 22,
                        divisions: 13,
                        activeColor: Palette.teal,
                        label: value.toStringAsFixed(0),
                        onChanged: (v) {
                          setSheet(() => value = v);
                          _setFont(v, persist: false);
                        },
                      ),
                    ),
                    const Text('A',
                        style: TextStyle(fontSize: 20, color: _consoleFg)),
                  ],
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: _consoleFg,
                      foregroundColor: _consoleBg,
                    ),
                    onPressed: () => Navigator.pop(ctx, value),
                    child: Text(L10n.t('common.save')),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (result != null) await _setFont(result);
  }

  Future<void> _setFont(double size, {bool persist = true}) async {
    setState(() => _fontSize = size.clamp(9, 22));
    _applyFont();
    if (!persist) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_fontKey, _fontSize);
  }

  void _applyFont() {
    _controller?.runJavaScript(
      'window.termSetFontSize(${_fontSize.toStringAsFixed(0)})',
    );
  }

  Future<void> _tmux() async {
    final controller = TextEditingController(text: 'momo');
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _consoleSurface,
        title: Text(L10n.t('term.tmux'),
            style: const TextStyle(color: _consoleFg)),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: const TextStyle(color: _consoleFg),
          decoration: const InputDecoration(labelText: 'Nama sesi tmux'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(L10n.t('common.cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: Text(L10n.t('common.run')),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.isEmpty) return;
    if (!RegExp(r'^[A-Za-z0-9_-]{1,32}$').hasMatch(name)) {
      _toast('Nama sesi hanya huruf, angka, - dan _.');
      return;
    }
    _sendLine('tmux new -A -s $name');
  }

  Future<void> _reconnect() async {
    await _stdout?.cancel();
    await _stderr?.cancel();
    _stdout = null;
    _stderr = null;
    _shell?.close();
    _shell = null;
    _selection = '';
    _initialSent = false;
    _controller?.runJavaScript('window.termClear()');
    if (mounted) setState(() => _ready = false);
    await _startShell();
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  void dispose() {
    _stdout?.cancel();
    _stderr?.cancel();
    _shell?.close();
    _input.dispose();
    _inputFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final host = context.select<AppState, String>(
      (s) => s.profile?.host ?? 'ssh',
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: _consoleSurface,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: _consoleBg,
        resizeToAvoidBottomInset: true,
        appBar: AppBar(
          backgroundColor: _consoleBg,
          foregroundColor: _consoleFg,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          bottom: const PreferredSize(
            preferredSize: Size.fromHeight(1),
            child: Divider(height: 1, color: _consoleBorder),
          ),
          title: Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: _ready ? Palette.teal : Palette.crimson,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  host,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: _consoleFg,
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: _ready ? () => _sendKey('\x03') : null,
              style: TextButton.styleFrom(
                foregroundColor: _consoleFg,
                minimumSize: const Size(42, 36),
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              child: const Text(
                '^C',
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Snippet cepat',
              onPressed: () => setState(() => _showSnippets = !_showSnippets),
              icon: Icon(
                Icons.code_rounded,
                size: 19,
                color: _showSnippets ? Palette.teal : _consoleMuted,
              ),
            ),
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert_rounded,
                  size: 19, color: _consoleFg),
              color: _consoleSurface,
              onSelected: (value) {
                switch (value) {
                  case 'copy':
                    _copySelection();
                  case 'paste':
                    _paste();
                  case 'font':
                    _pickFontSize();
                  case 'tmux':
                    _tmux();
                  case 'keys':
                    setState(() => _showKeys = !_showKeys);
                  case 'clear':
                    _controller?.runJavaScript('window.termClear()');
                  case 'reconnect':
                    _reconnect();
                }
              },
              itemBuilder: (_) => [
                _menuItem('copy', Icons.copy_rounded, L10n.t('term.copy')),
                _menuItem('paste', Icons.content_paste_rounded, L10n.t('term.paste')),
                _menuItem(
                  'font',
                  Icons.text_fields_rounded,
                  '${L10n.t('term.font')} · ${_fontSize.toStringAsFixed(0)}',
                ),
                _menuItem('tmux', Icons.grid_view_rounded, L10n.t('term.tmux')),
                _menuItem(
                  'keys',
                  _showKeys ? Icons.keyboard_hide_outlined : Icons.keyboard_outlined,
                  L10n.t('term.keys'),
                ),
                _menuItem('clear', Icons.clear_all_rounded, L10n.t('term.clear')),
                const PopupMenuDivider(),
                _menuItem('reconnect', Icons.refresh_rounded, L10n.t('term.reconnect')),
              ],
            ),
          ],
        ),
        body: Column(
          children: [
            if (_showSnippets)
              Container(
                height: 40,
                decoration: const BoxDecoration(
                  color: _consoleSurface,
                  border: Border(bottom: BorderSide(color: _consoleBorder)),
                ),
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  itemCount: _snippets.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 6),
                  itemBuilder: (_, i) {
                    final s = _snippets[i];
                    return GestureDetector(
                      onTap: _ready ? () => _sendLine(s) : null,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _consoleKey,
                          borderRadius: BorderRadius.circular(7),
                          border: Border.all(color: _consoleBorder),
                        ),
                        child: Text(
                          s,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 11.5,
                            color: _consoleFg,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),

            if (_error != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                color: Palette.crimson.withValues(alpha: 0.16),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _error!,
                        style: const TextStyle(
                          color: Color(0xFFFCA5A5),
                          fontSize: 12,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: _reconnect,
                      child: Text(
                        L10n.t('term.reconnect'),
                        style: const TextStyle(color: _consoleFg),
                      ),
                    ),
                  ],
                ),
              ),

            // Full-bleed xterm.js console canvas
            Expanded(
              child: Stack(
                children: [
                  if (_controller == null)
                    const Center(
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Palette.teal,
                      ),
                    )
                  else
                    WebViewWidget(controller: _controller!),
                  if (_connecting && _controller != null)
                    const Positioned(
                      left: 0,
                      right: 0,
                      top: 0,
                      child: LinearProgressIndicator(
                        minHeight: 2,
                        color: Palette.teal,
                        backgroundColor: Colors.transparent,
                      ),
                    ),
                ],
              ),
            ),

            // Dock bawah konsol yang aman dari navigasi sistem HP (`SafeArea bottom: true`)
            Container(
              decoration: const BoxDecoration(
                color: _consoleSurface,
                border: Border(top: BorderSide(color: _consoleBorder)),
              ),
              child: SafeArea(
                top: false,
                bottom: true,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_showKeys)
                      SizedBox(
                        height: 40,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 5,
                          ),
                          children: [
                            _ConsoleKey(
                              label: 'Esc',
                              onTap: _ready ? () => _sendKey('\x1b') : null,
                            ),
                            _ConsoleKey(
                              label: 'Tab',
                              onTap: _ready ? () => _sendKey('\t') : null,
                            ),
                            _ConsoleKey(
                              label: 'Ctrl',
                              active: _ctrl,
                              onTap: _ready
                                  ? () => setState(() {
                                        _ctrl = !_ctrl;
                                        _alt = false;
                                      })
                                  : null,
                            ),
                            _ConsoleKey(
                              label: 'Alt',
                              active: _alt,
                              onTap: _ready
                                  ? () => setState(() {
                                        _alt = !_alt;
                                        _ctrl = false;
                                      })
                                  : null,
                            ),
                            _ConsoleKey(
                              label: '↑',
                              onTap: _ready ? () => _sendKey('\x1b[A') : null,
                            ),
                            _ConsoleKey(
                              label: '↓',
                              onTap: _ready ? () => _sendKey('\x1b[B') : null,
                            ),
                            _ConsoleKey(
                              label: '←',
                              onTap: _ready ? () => _sendKey('\x1b[D') : null,
                            ),
                            _ConsoleKey(
                              label: '→',
                              onTap: _ready ? () => _sendKey('\x1b[C') : null,
                            ),
                            _ConsoleKey(
                              label: 'Home',
                              onTap: _ready ? () => _sendKey('\x1b[H') : null,
                            ),
                            _ConsoleKey(
                              label: 'End',
                              onTap: _ready ? () => _sendKey('\x1b[F') : null,
                            ),
                            for (final ch in const ['|', '-', '/', '~', '_', r'$'])
                              _ConsoleKey(
                                label: ch,
                                onTap: _ready ? () => _write(ch) : null,
                              ),
                          ],
                        ),
                      ),

                    // Baris input perintah monokrom tipis bergaya Ghostty/Termius
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 4, 10, 8),
                      child: Row(
                        children: [
                          Text(
                            _ctrl
                                ? '^'
                                : _alt
                                    ? '⌥'
                                    : '❯',
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: _ready ? Palette.teal : _consoleMuted,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: _input,
                              focusNode: _inputFocus,
                              autocorrect: false,
                              enableSuggestions: false,
                              cursorColor: Palette.teal,
                              textInputAction: TextInputAction.send,
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: _fontSize + 1,
                                color: _consoleFg,
                              ),
                              decoration: InputDecoration(
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                filled: false,
                                isDense: true,
                                contentPadding:
                                    const EdgeInsets.symmetric(vertical: 8),
                                hintText: _ctrl
                                    ? 'Ctrl + karakter…'
                                    : _alt
                                        ? 'Alt + karakter…'
                                        : 'Ketik perintah…',
                                hintStyle: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 13,
                                  color: _consoleMuted,
                                ),
                              ),
                              onSubmitted: (_) => _sendText(),
                            ),
                          ),
                          const SizedBox(width: 8),
                          GestureDetector(
                            onTap: _ready ? _sendText : null,
                            child: Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: _ready ? _consoleFg : _consoleKey,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.arrow_upward_rounded,
                                size: 16,
                                color: _ready ? _consoleBg : _consoleMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  PopupMenuItem<String> _menuItem(String value, IconData icon, String label) {
    return PopupMenuItem<String>(
      value: value,
      child: Row(
        children: [
          Icon(icon, size: 18, color: _consoleFg),
          const SizedBox(width: 12),
          Text(label, style: const TextStyle(color: _consoleFg, fontSize: 13.5)),
        ],
      ),
    );
  }
}

class _ConsoleKey extends StatelessWidget {
  const _ConsoleKey({
    required this.label,
    this.active = false,
    this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Padding(
      padding: const EdgeInsets.only(right: 5),
      child: Material(
        color: active ? Palette.teal : const Color(0xFF1F1F26),
        borderRadius: BorderRadius.circular(7),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(7),
          child: Container(
            constraints: const BoxConstraints(minWidth: 36),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(7),
              border: Border.all(
                color: active ? Palette.teal : const Color(0xFF2D2D36),
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: !enabled
                    ? const Color(0xFF52525B)
                    : active
                        ? Colors.white
                        : const Color(0xFFE4E4E7),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
