import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme.dart';
import '../services/nine_router_api.dart';

/// Input AI bergaya morphing clean (terinspirasi PromptInput):
/// - Ringkas saat idle (`height: 48`, rounded 24), melebar mulus dengan kurva spring
///   saat difokuskan atau memiliki lampiran.
/// - Tray lampiran meluncur ke atas dari balik kartu input + preview modal layar penuh.
/// - Toolbar bawah internal: pemilih model (morphing width), pemilih effort 3-bar
///   (`Low` / `Medium` / `Max Effort`), tombol `+` lampiran, dan tombol aksi bulat
///   (ArrowUp saat ada isi / Stop saat streaming).
class PromptInput extends StatefulWidget {
  const PromptInput({
    super.key,
    required this.controller,
    required this.selectedModelLabel,
    required this.effort,
    required this.attachments,
    required this.busy,
    required this.onSubmit,
    required this.onStop,
    required this.onPickModel,
    required this.onCycleEffort,
    required this.onPickAttachment,
    required this.onRemoveAttachment,
    this.placeholder = 'Tanya apa saja...',
    this.maxAttachments = 6,
  });

  final TextEditingController controller;
  final String selectedModelLabel;
  final String effort;
  final List<ChatAttachment> attachments;
  final bool busy;
  final VoidCallback onSubmit;
  final VoidCallback onStop;
  final VoidCallback onPickModel;
  final VoidCallback onCycleEffort;
  final VoidCallback onPickAttachment;
  final ValueChanged<String> onRemoveAttachment;
  final String placeholder;
  final int maxAttachments;

  @override
  State<PromptInput> createState() => _PromptInputState();
}

class _PromptInputState extends State<PromptInput> {
  final FocusNode _focusNode = FocusNode();
  bool _expanded = false;

  bool get _hasValue =>
      widget.controller.text.trim().isNotEmpty || widget.attachments.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_handleFocusChange);
    widget.controller.addListener(_handleTextChange);
    if (_hasValue) _expanded = true;
  }

  @override
  void didUpdateWidget(covariant PromptInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.attachments.isNotEmpty && !_expanded) {
      setState(() => _expanded = true);
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_handleFocusChange);
    widget.controller.removeListener(_handleTextChange);
    _focusNode.dispose();
    super.dispose();
  }

  void _handleFocusChange() {
    if (_focusNode.hasFocus) {
      if (!_expanded) setState(() => _expanded = true);
    } else if (!_hasValue && !widget.busy) {
      if (_expanded) setState(() => _expanded = false);
    }
  }

  void _handleTextChange() {
    if (_hasValue && !_expanded) {
      setState(() => _expanded = true);
    } else {
      setState(() {});
    }
  }

  void _expandAndFocus() {
    if (!_expanded) {
      setState(() => _expanded = true);
    }
    Future<void>.delayed(const Duration(milliseconds: 60), () {
      if (mounted) _focusNode.requestFocus();
    });
  }

  void _openPreview(ChatAttachment att) {
    if (!att.isImage) return;
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Tutup pratinjau',
      barrierColor: Colors.black.withValues(alpha: 0.72),
      transitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (ctx, _, __) => GestureDetector(
        onTap: () => Navigator.of(ctx).pop(),
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            child: Stack(
              children: [
                Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: Image.file(
                        File(att.path),
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: 16,
                  top: 12,
                  child: GestureDetector(
                    onTap: () => Navigator.of(ctx).pop(),
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: ctx.surface.withValues(alpha: 0.92),
                        shape: BoxShape.circle,
                        border: Border.all(color: ctx.border),
                      ),
                      child: Icon(Icons.close_rounded, size: 18, color: ctx.text),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      transitionBuilder: (_, anim, __, child) {
        final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutBack);
        return FadeTransition(
          opacity: anim,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.92, end: 1).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final cardBg = context.surface;
    final trayBg = isDark ? Palette.surfaceDarkAlt : const Color(0xFFF4F4F5);
    final borderColor = _focusNode.hasFocus
        ? (isDark
            ? Colors.white.withValues(alpha: 0.24)
            : Colors.black.withValues(alpha: 0.22))
        : context.border;
    final primaryBg = isDark ? const Color(0xFFFAFAFA) : Palette.ink;
    final primaryFg = isDark ? Palette.ink : Colors.white;
    final mutedFg = context.textSoft;

    final showTray = _expanded && widget.attachments.isNotEmpty;
    final canSend = _hasValue && !widget.busy;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
      child: Center(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 360),
          curve: Curves.easeOutBack,
          constraints: BoxConstraints(
            maxWidth: _expanded ? 540 : 340,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Independent Attachment Tray sliding up from behind the input card
              AnimatedContainer(
                duration: const Duration(milliseconds: 320),
                curve: Curves.easeOutCubic,
                height: showTray ? 62 : 0,
                clipBehavior: Clip.hardEdge,
                decoration: const BoxDecoration(),
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 220),
                  opacity: showTray ? 1 : 0,
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 18),
                    padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
                    decoration: BoxDecoration(
                      color: trayBg,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(16),
                      ),
                      border: Border(
                        top: BorderSide(color: context.border),
                        left: BorderSide(color: context.border),
                        right: BorderSide(color: context.border),
                      ),
                    ),
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: widget.attachments.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (_, i) {
                        final att = widget.attachments[i];
                        return _AttachmentThumb(
                          attachment: att,
                          onTap: () => _openPreview(att),
                          onRemove: () => widget.onRemoveAttachment(att.id),
                        );
                      },
                    ),
                  ),
                ),
              ),

              // Main Input Card
              GestureDetector(
                onTap: _expanded ? null : _expandAndFocus,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 360),
                  curve: Curves.easeOutCubic,
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: borderColor, width: 1),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black
                            .withValues(alpha: isDark ? 0.22 : 0.045),
                        blurRadius: _expanded ? 14 : 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: AnimatedSize(
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topCenter,
                    child: _expanded
                        ? _buildExpandedContent(
                            context,
                            primaryBg: primaryBg,
                            primaryFg: primaryFg,
                            mutedFg: mutedFg,
                            canSend: canSend,
                          )
                        : _buildCollapsedContent(
                            context,
                            primaryBg: primaryBg,
                            primaryFg: primaryFg,
                            mutedFg: mutedFg,
                          ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCollapsedContent(
    BuildContext context, {
    required Color primaryBg,
    required Color primaryFg,
    required Color mutedFg,
  }) {
    return SizedBox(
      height: 48,
      child: Row(
        children: [
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              widget.placeholder,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: mutedFg.withValues(alpha: 0.85),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: _ActionCircleButton(
              busy: widget.busy,
              canSend: false,
              bg: primaryBg.withValues(alpha: widget.busy ? 1 : 0.14),
              fg: widget.busy ? primaryFg : mutedFg,
              onTap: widget.busy ? widget.onStop : _expandAndFocus,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExpandedContent(
    BuildContext context, {
    required Color primaryBg,
    required Color primaryFg,
    required Color mutedFg,
    required bool canSend,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56, maxHeight: 156),
          child: TextField(
            controller: widget.controller,
            focusNode: _focusNode,
            minLines: 2,
            maxLines: 6,
            textInputAction: TextInputAction.newline,
            style: TextStyle(
              fontSize: 14,
              height: 1.48,
              color: context.text,
              fontWeight: FontWeight.w500,
            ),
            decoration: InputDecoration(
              hintText: widget.placeholder,
              hintStyle: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: mutedFg.withValues(alpha: 0.78),
              ),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              filled: false,
              contentPadding: const EdgeInsets.fromLTRB(16, 13, 16, 6),
              isDense: true,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 2, 8, 8),
          child: Row(
            children: [
              // Model selector with morphing width
              Flexible(
                child: _InlineControlButton(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    widget.onPickModel();
                  },
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _ModelMark(color: mutedFg),
                      const SizedBox(width: 6),
                      Flexible(
                        child: AnimatedSize(
                          duration: const Duration(milliseconds: 240),
                          curve: Curves.easeOutCubic,
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 200),
                            child: Text(
                              widget.selectedModelLabel,
                              key: ValueKey(widget.selectedModelLabel),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: context.text.withValues(alpha: 0.72),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 2),
              // Effort cycler with 3-bar dynamic icon
              _InlineControlButton(
                onTap: () {
                  HapticFeedback.selectionClick();
                  widget.onCycleEffort();
                },
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _DynamicBarsIcon(
                      level: widget.effort,
                      color: context.text.withValues(alpha: 0.65),
                    ),
                    const SizedBox(width: 5),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 240),
                      curve: Curves.easeOutCubic,
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 180),
                        child: Text(
                          widget.effort,
                          key: ValueKey(widget.effort),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: context.text.withValues(alpha: 0.68),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              // Attachment + button
              if (widget.attachments.length < widget.maxAttachments)
                SizedBox(
                  width: 30,
                  height: 30,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      widget.onPickAttachment();
                    },
                    child: Icon(
                      Icons.add_rounded,
                      size: 18,
                      color: context.text.withValues(alpha: 0.6),
                    ),
                  ),
                ),
              const SizedBox(width: 6),
              // Circular primary send / stop button
              _ActionCircleButton(
                busy: widget.busy,
                canSend: canSend,
                bg: (canSend || widget.busy)
                    ? primaryBg
                    : primaryBg.withValues(alpha: 0.14),
                fg: (canSend || widget.busy) ? primaryFg : mutedFg,
                onTap: () {
                  if (widget.busy) {
                    HapticFeedback.lightImpact();
                    widget.onStop();
                  } else if (canSend) {
                    HapticFeedback.selectionClick();
                    widget.onSubmit();
                  }
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _InlineControlButton extends StatelessWidget {
  const _InlineControlButton({required this.child, required this.onTap});

  final Widget child;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          child: child,
        ),
      ),
    );
  }
}

class _ActionCircleButton extends StatelessWidget {
  const _ActionCircleButton({
    required this.busy,
    required this.canSend,
    required this.bg,
    required this.fg,
    required this.onTap,
  });

  final bool busy;
  final bool canSend;
  final Color bg;
  final Color fg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: bg,
          shape: BoxShape.circle,
        ),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          transitionBuilder: (child, anim) => ScaleTransition(
            scale: anim,
            child: FadeTransition(opacity: anim, child: child),
          ),
          child: busy
              ? Icon(Icons.stop_rounded, key: const ValueKey('stop'), size: 15, color: fg)
              : Icon(
                  Icons.arrow_upward_rounded,
                  key: const ValueKey('send'),
                  size: 16,
                  color: fg,
                ),
        ),
      ),
    );
  }
}

class _ModelMark extends StatelessWidget {
  const _ModelMark({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size(13, 13),
      painter: _ModelMarkPainter(color),
    );
  }
}

class _ModelMarkPainter extends CustomPainter {
  const _ModelMarkPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final c = Offset(size.width / 2, size.height / 2);
    canvas.drawCircle(c, size.width * 0.38, p);
    canvas.drawCircle(
      c,
      1.6,
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant _ModelMarkPainter old) => old.color != color;
}

class _DynamicBarsIcon extends StatelessWidget {
  const _DynamicBarsIcon({required this.level, required this.color});

  final String level;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final isMed = level == 'Medium' || level == 'Max Effort';
    final isHigh = level == 'Max Effort';
    return SizedBox(
      width: 13,
      height: 13,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _bar(4.5, 1.0),
          _bar(7.5, isMed ? 1.0 : 0.28),
          _bar(10.5, isHigh ? 1.0 : 0.28),
        ],
      ),
    );
  }

  Widget _bar(double h, double opacity) {
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 220),
      opacity: opacity,
      child: Container(
        width: 2.5,
        height: h,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(1),
        ),
      ),
    );
  }
}

class _AttachmentThumb extends StatelessWidget {
  const _AttachmentThumb({
    required this.attachment,
    required this.onTap,
    required this.onRemove,
  });

  final ChatAttachment attachment;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: context.surface,
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: context.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: attachment.isImage
                ? Image.file(
                    File(attachment.path),
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Icon(
                      Icons.image_outlined,
                      size: 18,
                      color: context.textSoft,
                    ),
                  )
                : Padding(
                    padding: const EdgeInsets.all(5),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.description_outlined,
                          size: 16,
                          color: context.textSoft,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          attachment.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 8,
                            color: context.textSoft,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
          Positioned(
            top: 3,
            right: 3,
            child: GestureDetector(
              onTap: onRemove,
              child: Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  color: context.surface.withValues(alpha: 0.92),
                  shape: BoxShape.circle,
                  border: Border.all(color: context.border),
                ),
                child: Icon(
                  Icons.close_rounded,
                  size: 10,
                  color: context.text,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
