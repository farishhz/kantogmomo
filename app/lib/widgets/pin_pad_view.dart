import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme.dart';

/// Keypad PIN melingkar minimalis bergaya Auth30 untuk Kantong Momo:
/// dipakai seragam pada layar Masukkan PIN, Buat PIN, dan Konfirmasi PIN.
class PinPadView extends StatefulWidget {
  const PinPadView({
    super.key,
    required this.heading,
    required this.description,
    required this.onCompleted,
    this.pinLength = 4,
    this.errorText,
    this.errorSignal = 0,
    this.busy = false,
    this.showBrand = false,
    this.onBiometric,
    this.biometricLabel,
    this.footerPrompt,
    this.footerActionLabel,
    this.onFooterAction,
  });

  final String heading;
  final String description;
  final int pinLength;
  final ValueChanged<String> onCompleted;
  final String? errorText;

  /// Naikkan nilainya setiap kali PIN salah/tidak cocok untuk memicu animasi getar & reset digit.
  final int errorSignal;
  final bool busy;
  final bool showBrand;
  final VoidCallback? onBiometric;
  final String? biometricLabel;
  final String? footerPrompt;
  final String? footerActionLabel;
  final VoidCallback? onFooterAction;

  @override
  State<PinPadView> createState() => _PinPadViewState();
}

class _PinPadViewState extends State<PinPadView>
    with SingleTickerProviderStateMixin {
  String _pin = '';
  bool _showErrorDots = false;
  late final AnimationController _shakeCtrl;

  @override
  void initState() {
    super.initState();
    _shakeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );
  }

  @override
  void didUpdateWidget(covariant PinPadView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.errorSignal != oldWidget.errorSignal) {
      _triggerErrorShake();
    } else if (widget.heading != oldWidget.heading ||
        widget.pinLength != oldWidget.pinLength) {
      // Saat berpindah tahap (Buat PIN -> Konfirmasi PIN), kosongkan input bersih.
      _pin = '';
      _showErrorDots = false;
    }
  }

  @override
  void dispose() {
    _shakeCtrl.dispose();
    super.dispose();
  }

  void _triggerErrorShake() {
    HapticFeedback.heavyImpact();
    setState(() => _showErrorDots = true);
    _shakeCtrl.forward(from: 0).then((_) {
      if (!mounted) return;
      setState(() {
        _pin = '';
        _showErrorDots = false;
      });
    });
  }

  void _append(String digit) {
    if (widget.busy || _pin.length >= widget.pinLength) return;
    HapticFeedback.lightImpact();
    final next = '$_pin$digit';
    setState(() {
      _pin = next;
      _showErrorDots = false;
    });
    if (next.length == widget.pinLength) {
      Future.delayed(const Duration(milliseconds: 90), () {
        if (!mounted || _pin != next) return;
        widget.onCompleted(next);
      });
    }
  }

  void _backspace() {
    if (widget.busy || _pin.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() {
      _pin = _pin.substring(0, _pin.length - 1);
      _showErrorDots = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final keySize = screenWidth < 360 ? 60.0 : 66.0;
    final gap = screenWidth < 360 ? 14.0 : 18.0;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 304),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.showBrand) ...[
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.circle, size: 7, color: Palette.crimson),
                    const SizedBox(width: 4),
                    const Icon(Icons.circle, size: 7, color: Palette.teal),
                    const SizedBox(width: 8),
                    Text(
                      'Kantong ',
                      style: context.theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w500,
                        color: context.textSoft,
                      ),
                    ),
                    Text(
                      'Momo',
                      style: context.theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
              ],

              // Heading & Deskripsi
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: Column(
                  key: ValueKey('${widget.heading}|${widget.description}'),
                  children: [
                    Text(
                      widget.heading,
                      textAlign: TextAlign.center,
                      style: context.theme.textTheme.headlineSmall?.copyWith(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      widget.description,
                      textAlign: TextAlign.center,
                      style: context.theme.textTheme.bodyMedium?.copyWith(
                        color: context.textSoft,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 30),

              // Indikator titik PIN + animasi getar saat salah
              AnimatedBuilder(
                animation: _shakeCtrl,
                builder: (context, child) {
                  final t = _shakeCtrl.value;
                  final dx = math.sin(t * math.pi * 6) * (1 - t) * 10;
                  return Transform.translate(offset: Offset(dx, 0), child: child);
                },
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(widget.pinLength, (index) {
                    final filled = index < _pin.length;
                    final fillColor = _showErrorDots
                        ? Palette.crimson
                        : context.text;
                    return Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: widget.pinLength > 6 ? 5 : 7,
                      ),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        curve: Curves.easeOut,
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: filled ? fillColor : Colors.transparent,
                          border: Border.all(
                            color: _showErrorDots
                                ? Palette.crimson
                                : (filled
                                    ? fillColor
                                    : context.text.withValues(alpha: 0.25)),
                            width: 1.5,
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ),

              // Slot pesan error/status tetap agar keypad tidak meloncat
              SizedBox(
                height: 30,
                child: Center(
                  child: widget.busy
                      ? SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: context.textSoft,
                          ),
                        )
                      : (widget.errorText != null &&
                              widget.errorText!.isNotEmpty)
                          ? Text(
                              widget.errorText!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Palette.crimson,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            )
                          : null,
                ),
              ),
              const SizedBox(height: 12),

              // Grid keypad melingkar 3x4 ala Auth30
              _buildRow(['1', '2', '3'], keySize, gap),
              SizedBox(height: gap),
              _buildRow(['4', '5', '6'], keySize, gap),
              SizedBox(height: gap),
              _buildRow(['7', '8', '9'], keySize, gap),
              SizedBox(height: gap),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (widget.onBiometric != null)
                    _ActionKey(
                      size: keySize,
                      tooltip: widget.biometricLabel ?? 'Biometrik',
                      icon: Icons.fingerprint_rounded,
                      iconSize: 26,
                      enabled: !widget.busy,
                      onTap: widget.onBiometric!,
                    )
                  else
                    SizedBox(width: keySize, height: keySize),
                  SizedBox(width: gap),
                  _DigitKey(
                    digit: '0',
                    size: keySize,
                    enabled: !widget.busy,
                    onTap: () => _append('0'),
                  ),
                  SizedBox(width: gap),
                  _ActionKey(
                    size: keySize,
                    tooltip: 'Hapus',
                    icon: Icons.backspace_outlined,
                    iconSize: 22,
                    enabled: !widget.busy && _pin.isNotEmpty,
                    onTap: _backspace,
                  ),
                ],
              ),

              // Prompt bawah (mis. Lupa PIN? Reset / Ulangi langkah)
              if (widget.footerActionLabel != null &&
                  widget.onFooterAction != null) ...[
                const SizedBox(height: 34),
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 4,
                  children: [
                    if (widget.footerPrompt != null &&
                        widget.footerPrompt!.isNotEmpty)
                      Text(
                        widget.footerPrompt!,
                        style: TextStyle(
                          fontSize: 13.5,
                          color: context.textSoft,
                        ),
                      ),
                    GestureDetector(
                      onTap: widget.busy ? null : widget.onFooterAction,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 2,
                          vertical: 4,
                        ),
                        child: Text(
                          widget.footerActionLabel!,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: context.text,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRow(List<String> digits, double size, double gap) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < digits.length; i++) ...[
          if (i > 0) SizedBox(width: gap),
          _DigitKey(
            digit: digits[i],
            size: size,
            enabled: !widget.busy,
            onTap: () => _append(digits[i]),
          ),
        ],
      ],
    );
  }
}

class _DigitKey extends StatelessWidget {
  const _DigitKey({
    required this.digit,
    required this.size,
    required this.enabled,
    required this.onTap,
  });

  final String digit;
  final double size;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bg = context.surface;
    final splash = context.isDark
        ? Colors.white.withValues(alpha: 0.10)
        : Colors.black.withValues(alpha: 0.06);

    return SizedBox(
      width: size,
      height: size,
      child: Material(
        color: bg,
        shape: CircleBorder(
          side: BorderSide(color: context.border, width: 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: enabled ? onTap : null,
          splashColor: splash,
          highlightColor: splash,
          child: Center(
            child: Text(
              digit,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w500,
                color: context.text,
                height: 1.0,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ActionKey extends StatelessWidget {
  const _ActionKey({
    required this.size,
    required this.tooltip,
    required this.icon,
    required this.iconSize,
    required this.enabled,
    required this.onTap,
  });

  final double size;
  final String tooltip;
  final IconData icon;
  final double iconSize;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tooltip,
      enabled: enabled,
      child: SizedBox(
        width: size,
        height: size,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 140),
          opacity: enabled ? 1.0 : 0.32,
          child: Material(
            color: Colors.transparent,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: enabled ? onTap : null,
              child: Center(
                child: Icon(
                  icon,
                  size: iconSize,
                  color: context.textSoft,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
