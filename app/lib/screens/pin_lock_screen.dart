import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../services/pin_service.dart';
import '../state/app_state.dart';
import '../widgets/pin_pad_view.dart';

/// Layar kunci PIN Kantong Momo (gaya Auth30 keypad melingkar minimalis).
class PinLockScreen extends StatefulWidget {
  const PinLockScreen({super.key});

  @override
  State<PinLockScreen> createState() => _PinLockScreenState();
}

class _PinLockScreenState extends State<PinLockScreen> {
  int _pinLength = 4;
  String? _error;
  int _errorSignal = 0;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    _loadLength();
  }

  Future<void> _loadLength() async {
    final len = await PinService.instance.pinLength();
    if (!mounted || len == _pinLength) return;
    setState(() => _pinLength = len);
  }

  Future<void> _unlock(String pin) async {
    if (_checking) return;
    setState(() {
      _checking = true;
      _error = null;
    });
    final ok = await PinService.instance.verify(pin);
    if (!mounted) return;
    if (!ok) {
      setState(() {
        _checking = false;
        _error = L10n.t('pin.wrong');
        _errorSignal++;
      });
      return;
    }
    final state = context.read<AppState>();
    Navigator.of(context).pushReplacementNamed(
      state.isConnected ? '/home' : '/connect',
    );
  }

  Future<void> _confirmReset() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Lupa PIN?'),
        content: const Text(
          'Untuk menjaga keamanan kredensial SSH di perangkat ini, PIN tidak dapat dilihat kembali.\n\n'
          'Reset akan menghapus PIN dan seluruh profil server tersimpan di perangkat ini.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(L10n.t('common.cancel')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Palette.crimson),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Reset Data'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final state = context.read<AppState>();
    state.disconnect();
    await state.store.clearProfile();
    await state.store.saveProfiles(const []);
    await PinService.instance.clear();
    if (!mounted) return;
    Navigator.of(context).pushReplacementNamed('/connect');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: PinPadView(
          showBrand: true,
          heading: 'Masukkan PIN',
          description:
              'Gunakan PIN $_pinLength digit untuk membuka Kantong Momo.',
          pinLength: _pinLength,
          busy: _checking,
          errorText: _error,
          errorSignal: _errorSignal,
          onCompleted: _unlock,
          footerPrompt: 'Lupa PIN?',
          footerActionLabel: 'Reset',
          onFooterAction: _confirmReset,
        ),
      ),
    );
  }
}
