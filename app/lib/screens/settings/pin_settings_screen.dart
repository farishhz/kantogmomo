import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../services/pin_service.dart';
import '../../widgets/pin_pad_view.dart';

enum _PinFlowMode { create, change, disable }

class PinSettingsScreen extends StatefulWidget {
  const PinSettingsScreen({super.key});

  @override
  State<PinSettingsScreen> createState() => _PinSettingsScreenState();
}

class _PinSettingsScreenState extends State<PinSettingsScreen> {
  bool _enabled = false;
  int _pinLength = 4;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final enabled = await PinService.instance.hasPin();
    final len = enabled ? await PinService.instance.pinLength() : 4;
    if (!mounted) return;
    setState(() {
      _enabled = enabled;
      _pinLength = len;
      _loaded = true;
    });
  }

  void _toast(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _openFlow(_PinFlowMode mode) async {
    final done = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => _PinFlowScreen(
          mode: mode,
          currentPinLength: _pinLength,
        ),
      ),
    );
    if (done != true || !mounted) return;
    await _refresh();
    if (!mounted) return;
    switch (mode) {
      case _PinFlowMode.create:
      case _PinFlowMode.change:
        _toast(L10n.t('pinSettings.saved'));
      case _PinFlowMode.disable:
        _toast(L10n.t('pin.disabled'));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(L10n.t('pinSettings.title'))),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
          : ListView(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 36),
              children: [
                // Status PIN saat ini
                SoftCard(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Icon(
                        _enabled
                            ? Icons.lock_outline_rounded
                            : Icons.lock_open_rounded,
                        size: 22,
                        color: _enabled ? Palette.teal : context.textSoft,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: BoxDecoration(
                                    color: _enabled
                                        ? Palette.teal
                                        : context.textSoft,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 7),
                                Text(
                                  _enabled
                                      ? L10n.t('pinSettings.on')
                                      : L10n.t('pinSettings.off'),
                                  style: context.theme.textTheme.titleMedium,
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              _enabled
                                  ? 'PIN $_pinLength digit aktif di Android Keystore.'
                                  : L10n.t('settings.pinLockSub'),
                              style: context.theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // Aksi PIN dalam 1 kartu hairline bersih
                SoftCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      _ActionRow(
                        icon: _enabled
                            ? Icons.password_rounded
                            : Icons.dialpad_rounded,
                        title: _enabled
                            ? L10n.t('pinSettings.change')
                            : L10n.t('pinSettings.set'),
                        subtitle: _enabled
                            ? 'Ubah PIN 4 digit yang dipakai saat membuka aplikasi'
                            : 'Buat PIN 4 digit untuk melindungi akses SSH',
                        onTap: () => _openFlow(
                          _enabled ? _PinFlowMode.change : _PinFlowMode.create,
                        ),
                      ),
                      if (_enabled) ...[
                        Divider(height: 1, indent: 48, color: context.border),
                        _ActionRow(
                          icon: Icons.lock_open_rounded,
                          title: L10n.t('pinSettings.disable'),
                          subtitle: 'Matikan kunci PIN saat membuka aplikasi',
                          destructive: true,
                          onTap: () => _openFlow(_PinFlowMode.disable),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // Catatan keamanan minimalis
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Icon(
                          Icons.info_outline_rounded,
                          size: 15,
                          color: context.textSoft,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          L10n.t('pinSettings.recovery'),
                          style: context.theme.textTheme.bodySmall?.copyWith(
                            height: 1.45,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.destructive = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final fg = destructive ? Palette.crimson : context.text;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(
          children: [
            Icon(icon, size: 19, color: fg),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: context.theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: fg,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: context.theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: context.textSoft,
            ),
          ],
        ),
      ),
    );
  }
}

enum _PinStep { verifyCurrent, enterNew, confirmNew }

/// Layar penuh keypad Auth30 untuk Buat PIN, Konfirmasi PIN, Ganti PIN, dan Nonaktifkan PIN.
class _PinFlowScreen extends StatefulWidget {
  const _PinFlowScreen({
    required this.mode,
    required this.currentPinLength,
  });

  final _PinFlowMode mode;
  final int currentPinLength;

  @override
  State<_PinFlowScreen> createState() => _PinFlowScreenState();
}

class _PinFlowScreenState extends State<_PinFlowScreen> {
  late _PinStep _step;
  String? _draftPin;
  String? _error;
  int _errorSignal = 0;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _step = widget.mode == _PinFlowMode.create
        ? _PinStep.enterNew
        : _PinStep.verifyCurrent;
  }

  Future<void> _handleCompleted(String pin) async {
    if (_busy) return;
    switch (_step) {
      case _PinStep.verifyCurrent:
        setState(() {
          _busy = true;
          _error = null;
        });
        final ok = await PinService.instance.verify(pin);
        if (!mounted) return;
        if (!ok) {
          setState(() {
            _busy = false;
            _error = L10n.t('pinSettings.wrongCurrent');
            _errorSignal++;
          });
          return;
        }
        if (widget.mode == _PinFlowMode.disable) {
          await PinService.instance.clear();
          if (!mounted) return;
          HapticFeedback.mediumImpact();
          Navigator.of(context).pop(true);
          return;
        }
        setState(() {
          _busy = false;
          _error = null;
          _step = _PinStep.enterNew;
        });

      case _PinStep.enterNew:
        setState(() {
          _draftPin = pin;
          _error = null;
          _step = _PinStep.confirmNew;
        });

      case _PinStep.confirmNew:
        if (pin != _draftPin) {
          setState(() {
            _error = L10n.t('pin.mismatch');
            _errorSignal++;
          });
          return;
        }
        setState(() {
          _busy = true;
          _error = null;
        });
        await PinService.instance.setPin(pin);
        if (!mounted) return;
        HapticFeedback.mediumImpact();
        Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final (heading, description, pinLength) = switch (_step) {
      _PinStep.verifyCurrent => (
          widget.mode == _PinFlowMode.disable
              ? 'Nonaktifkan PIN'
              : 'PIN saat ini',
          widget.mode == _PinFlowMode.disable
              ? 'Masukkan PIN ${widget.currentPinLength} digit untuk mematikan kunci aplikasi.'
              : 'Verifikasi PIN ${widget.currentPinLength} digit lama terlebih dahulu.',
          widget.currentPinLength,
        ),
      _PinStep.enterNew => (
          'Buat PIN baru',
          'Masukkan 4 digit angka untuk mengunci Kantong Momo.',
          4,
        ),
      _PinStep.confirmNew => (
          'Konfirmasi PIN',
          'Masukkan ulang 4 digit PIN yang sama.',
          4,
        ),
    };

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
        ),
      ),
      body: SafeArea(
        top: false,
        child: PinPadView(
          heading: heading,
          description: description,
          pinLength: pinLength,
          busy: _busy,
          errorText: _error,
          errorSignal: _errorSignal,
          onCompleted: _handleCompleted,
          footerPrompt: _step == _PinStep.confirmNew ? 'Salah ketik?' : null,
          footerActionLabel:
              _step == _PinStep.confirmNew ? 'Ubah PIN awal' : null,
          onFooterAction: _step == _PinStep.confirmNew
              ? () => setState(() {
                    _draftPin = null;
                    _error = null;
                    _step = _PinStep.enterNew;
                  })
              : null,
        ),
      ),
    );
  }
}
