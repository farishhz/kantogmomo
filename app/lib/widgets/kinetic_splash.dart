import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';

import '../core/theme.dart';

/// Splash Screen kinetik 60 FPS anti-freeze bergaya TransGood:
/// - Seluruh `PathMetric` dan `Paint` di-pre-cache sekali saja (0 alokasi berat per frame).
/// - Subtitle dipisah ke widget GPU-composited (`FadeTransition` / `SlideTransition`)
///   sehingga `CustomPainter` tidak pernah memanggil `TextPainter.layout()` di tiap frame.
/// - Animasi baru dimulai setelah frame pertama Android selesai warmup agar tidak pernah loncat.
class KineticSplashView extends StatelessWidget {
  const KineticSplashView({
    super.key,
    required this.animation,
    required this.durationMs,
    required this.isDark,
  });

  final Animation<double> animation;
  final double durationMs;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final bg = isDark ? const Color(0xFF111216) : Colors.white;
    final muted = isDark ? const Color(0xFFA1A1AA) : Palette.inkSoft;

    final subCurve = CurvedAnimation(
      parent: animation,
      curve: const Interval(0.62, 0.96, curve: Curves.easeOutCubic),
    );

    return ColoredBox(
      color: bg,
      child: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(
            child: AnimatedBuilder(
              animation: animation,
              builder: (context, _) => CustomPaint(
                isComplex: true,
                willChange: true,
                painter: _KineticSplashPainter(
                  elapsedMs: animation.value * durationMs,
                  isDark: isDark,
                ),
              ),
            ),
          ),
          // Subjudul dikomposisi langsung oleh GPU tanpa TextPainter di setiap frame
          Align(
            alignment: const Alignment(0, 0.16),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: FadeTransition(
                opacity: subCurve,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0, 0.25),
                    end: Offset.zero,
                  ).animate(subCurve),
                  child: Text(
                    'Satu kantong. Semua server & Proxmox.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      letterSpacing: -0.1,
                      color: muted,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CachedPath {
  final List<PathMetric> metrics;
  _CachedPath(Path path) : metrics = path.computeMetrics().toList(growable: false);

  void drawTrimmed(Canvas canvas, double startFrac, double endFrac, Paint paint) {
    final s = startFrac.clamp(0.0, 1.0);
    final e = endFrac.clamp(0.0, 1.0);
    if (e <= s) return;
    for (final m in metrics) {
      final len = m.length;
      if (len <= 0) continue;
      canvas.drawPath(m.extractPath(len * s, len * e), paint);
    }
  }
}

class _CachedGlyph {
  final int charIndex;
  final bool isBold;
  final _CachedPath cached;
  final Color leadColor;

  const _CachedGlyph({
    required this.charIndex,
    required this.isBold,
    required this.cached,
    required this.leadColor,
  });
}

class _KineticSplashPainter extends CustomPainter {
  _KineticSplashPainter({required this.elapsedMs, required this.isDark});

  final double elapsedMs;
  final bool isDark;

  static const _crimson = Color(0xFFE30A16);
  static const _teal = Color(0xFF00A19A);
  static const _blue = Color(0xFF0275C4);
  static const _amber = Color(0xFFEA580C);

  static const _chasePalette = <Color>[
    _crimson,
    _teal,
    _blue,
    _amber,
    _teal,
    _crimson,
    _blue,
    _crimson,
    _teal,
    _amber,
    _blue,
  ];

  // Pre-cached PathMetrics — dihitung 1x seumur hidup aplikasi (0 alokasi per frame).
  static final _CachedPath _stemPath = _CachedPath(
    Path()
      ..moveTo(20, 16)
      ..lineTo(20, 72),
  );
  static final _CachedPath _routePath = _CachedPath(
    Path()
      ..moveTo(20, 44)
      ..lineTo(38, 22)
      ..quadraticBezierTo(43, 16, 47, 23)
      ..lineTo(54, 48)
      ..quadraticBezierTo(56, 54, 60, 48)
      ..lineTo(68, 24)
      ..quadraticBezierTo(71, 16, 72, 24)
      ..lineTo(72, 68),
  );
  static final _CachedPath _lowerBranchPath = _CachedPath(
    Path()
      ..moveTo(28, 35)
      ..lineTo(44, 68),
  );
  static final List<_CachedGlyph> _wordmarkGlyphs = _buildWordmarkGlyphs();

  // Reusable paints
  static final Paint _strokePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  static final Paint _gradRoutePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..strokeWidth = 6.2
    ..shader = const LinearGradient(
      colors: [_crimson, _blue, _teal],
      stops: [0.0, 0.45, 1.0],
    ).createShader(const Rect.fromLTWH(18, 14, 58, 58));
  static final Paint _dotPaint = Paint()..style = PaintingStyle.fill;
  static final Paint _ringPaint = Paint()..style = PaintingStyle.stroke;

  static double _easeOutCubic(double t) {
    final c = t.clamp(0.0, 1.0);
    final inv = 1.0 - c;
    return 1.0 - inv * inv * inv;
  }

  static double _easeOutBack(double t) {
    final c = t.clamp(0.0, 1.0);
    const c1 = 1.70158;
    const c3 = c1 + 1.0;
    final d = c - 1.0;
    return 1.0 + c3 * d * d * d + c1 * d * d;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final ink = isDark ? const Color(0xFFFAFAFA) : Palette.ink;
    final muted = isDark ? const Color(0xFFA1A1AA) : Palette.inkSoft;
    final cx = size.width * 0.5;
    final cy = size.height * 0.45;

    // 1. Bare geometric server-route 'KM' emblem (82x82)
    const markSize = 80.0;
    _paintEmblem(canvas, Offset(cx - markSize * 0.5, cy - 96.0), markSize, ink);

    // 2. Multi-color trim-path draw-on wordmark "Kantong Momo" (viewBox 222x32)
    final wmWidth = math.min(size.width - 56.0, 244.0);
    final wmScale = wmWidth / 222.0;
    _paintWordmark(canvas, Offset(cx - wmWidth * 0.5, cy + 4.0), wmScale, ink, muted);
  }

  void _paintEmblem(Canvas canvas, Offset origin, double size, Color ink) {
    final s = size / 88.0;
    canvas.save();
    canvas.translate(origin.dx, origin.dy);
    canvas.scale(s, s);

    final stemT = _easeOutCubic(elapsedMs / 240.0);
    final routeT = _easeOutCubic((elapsedMs - 70.0) / 360.0);
    final branchT = _easeOutCubic((elapsedMs - 150.0) / 220.0);

    if (stemT > 0) {
      _strokePaint
        ..color = ink
        ..strokeWidth = 6.2;
      _stemPath.drawTrimmed(canvas, 0, stemT, _strokePaint);
    }

    if (branchT > 0) {
      _strokePaint
        ..color = ink.withValues(alpha: 0.72)
        ..strokeWidth = 5.4;
      _lowerBranchPath.drawTrimmed(canvas, 0, branchT, _strokePaint);
    }

    if (routeT > 0) {
      _routePath.drawTrimmed(canvas, 0, routeT, _gradRoutePaint);
    }

    final originScale = _easeOutBack(elapsedMs / 190.0).clamp(0.0, 1.2);
    if (originScale > 0) {
      _dotPaint.color = _crimson;
      canvas.drawCircle(const Offset(20, 16), 5.8 * originScale, _dotPaint);
    }

    final termScale = _easeOutBack((elapsedMs - 340.0) / 200.0).clamp(0.0, 1.2);
    if (termScale > 0) {
      final p1 = ((elapsedMs - 380.0) / 420.0).clamp(0.0, 1.0);
      final p2 = ((elapsedMs - 500.0) / 420.0).clamp(0.0, 1.0);
      if (p1 > 0 && p1 < 1) {
        _ringPaint
          ..strokeWidth = 2.0 * (1.0 - p1)
          ..color = _teal.withValues(alpha: (1.0 - p1) * 0.5);
        canvas.drawCircle(const Offset(72, 68), 6.0 + p1 * 17.0, _ringPaint);
      }
      if (p2 > 0 && p2 < 1) {
        _ringPaint
          ..strokeWidth = 2.0 * (1.0 - p2)
          ..color = _teal.withValues(alpha: (1.0 - p2) * 0.45);
        canvas.drawCircle(const Offset(72, 68), 6.0 + p2 * 17.0, _ringPaint);
      }
      _dotPaint.color = _teal;
      canvas.drawCircle(const Offset(72, 68), 6.0 * termScale, _dotPaint);
    }

    canvas.restore();
  }

  void _paintWordmark(
    Canvas canvas,
    Offset origin,
    double scale,
    Color ink,
    Color muted,
  ) {
    canvas.save();
    canvas.translate(origin.dx, origin.dy);
    canvas.scale(scale, scale);

    for (final g in _wordmarkGlyphs) {
      final startMs = 240.0 + g.charIndex * 32.0;
      const durMs = 240.0;
      final leadT = _easeOutCubic((elapsedMs - startMs) / durMs);
      if (leadT <= 0) continue;

      final inkT = _easeOutCubic((elapsedMs - (startMs + 60.0)) / durMs);
      final sw = g.isBold ? 3.35 : 2.35;

      if (inkT < 1.0) {
        _strokePaint
          ..color = g.leadColor
          ..strokeWidth = sw;
        g.cached.drawTrimmed(canvas, math.max(0.0, inkT - 0.08), leadT, _strokePaint);
      }
      if (inkT > 0) {
        _strokePaint
          ..color = g.isBold ? ink : muted
          ..strokeWidth = sw;
        g.cached.drawTrimmed(canvas, 0.0, inkT, _strokePaint);
      }
    }

    canvas.restore();
  }

  static List<_CachedGlyph> _buildWordmarkGlyphs() {
    final list = <_CachedGlyph>[];
    void add(int ch, bool bold, List<Path> paths) {
      final col = _chasePalette[ch % _chasePalette.length];
      for (final p in paths) {
        list.add(_CachedGlyph(
          charIndex: ch,
          isBold: bold,
          cached: _CachedPath(p),
          leadColor: col,
        ));
      }
    }

    Path line(double x1, double y1, double x2, double y2) =>
        Path()..moveTo(x1, y1)..lineTo(x2, y2);
    Path oval(double cx, double cy, double rx, double ry) =>
        Path()..addOval(Rect.fromCenter(center: Offset(cx, cy), width: rx * 2, height: ry * 2));

    add(0, false, [
      line(4, 6, 4, 25),
      Path()..moveTo(17, 6)..lineTo(4.5, 16.5)..lineTo(17.5, 25),
    ]);
    add(1, false, [oval(28.5, 18.8, 6.0, 6.2), line(34.5, 12.6, 34.5, 25)]);
    add(2, false, [
      line(41, 12.5, 41, 25),
      Path()..moveTo(41, 17)..cubicTo(42, 11.8, 52, 11.8, 52.5, 17.2)..lineTo(52.5, 25),
    ]);
    add(3, false, [
      line(62.5, 7.5, 62.5, 21.5),
      Path()..moveTo(62.5, 21.5)..quadraticBezierTo(62.5, 25.2, 67.5, 24.8),
      line(58.5, 13, 67.5, 13),
    ]);
    add(4, false, [oval(78.5, 18.8, 6.2, 6.2)]);
    add(5, false, [
      line(91, 12.5, 91, 25),
      Path()..moveTo(91, 17)..cubicTo(92, 11.8, 102, 11.8, 102.5, 17.2)..lineTo(102.5, 25),
    ]);
    add(6, false, [
      oval(115, 18.6, 5.8, 6.0),
      Path()
        ..moveTo(120.8, 12.6)
        ..lineTo(120.8, 25.2)
        ..cubicTo(120.8, 30.8, 111.5, 31.2, 109.5, 28.0),
    ]);
    add(7, true, [
      Path()
        ..moveTo(134, 25)
        ..lineTo(134, 6.5)
        ..lineTo(145, 19.5)
        ..lineTo(156, 6.5)
        ..lineTo(156, 25),
    ]);
    add(8, true, [oval(168.5, 18.8, 6.2, 6.2)]);
    add(9, true, [
      line(181, 12.5, 181, 25),
      Path()..moveTo(181, 17)..cubicTo(182, 11.8, 190.5, 11.8, 191, 17.2)..lineTo(191, 25),
      Path()..moveTo(191, 17)..cubicTo(192, 11.8, 200.5, 11.8, 201, 17.2)..lineTo(201, 25),
    ]);
    add(10, true, [oval(213.5, 18.8, 6.2, 6.2)]);
    return list;
  }

  @override
  bool shouldRepaint(covariant _KineticSplashPainter old) =>
      old.elapsedMs != elapsedMs || old.isDark != isDark;
}
