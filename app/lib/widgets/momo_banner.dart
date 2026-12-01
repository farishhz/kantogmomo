import 'package:flutter/material.dart';

import '../core/theme.dart';

/// Kartu banner bergaya TransGood Kartu:
/// - Aset 3D plush Momo penuh di sisi kanan dengan latar #F4F6FA (light) / gelap bersih (dark).
/// - Gradasi scrim halus di sisi kiri sehingga judul, status, & metrik terbaca tajam.
class MomoFeatureBanner extends StatelessWidget {
  const MomoFeatureBanner({
    super.key,
    required this.assetPath,
    required this.title,
    this.eyebrow,
    this.eyebrowDotColor,
    this.subtitle,
    this.trailingAction,
    this.height = 132,
  });

  final String assetPath;
  final String title;
  final String? eyebrow;
  final Color? eyebrowDotColor;
  final String? subtitle;
  final Widget? trailingAction;
  final double height;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final baseBg = isDark ? Palette.surfaceDark : const Color(0xFFF4F6FA);

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Container(
        height: height,
        width: double.infinity,
        decoration: BoxDecoration(
          color: baseBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: context.border),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Banner 3D plush Momo di sisi kanan
            Positioned.fill(
              child: Opacity(
                opacity: isDark ? 0.82 : 1.0,
                child: Image.asset(
                  assetPath,
                  fit: BoxFit.cover,
                  alignment: Alignment.centerRight,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
            ),
            // Scrim halus di sisi kiri agar tipografi selalu kontras dan bersih
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    stops: const [0.0, 0.50, 0.72, 1.0],
                    colors: isDark
                        ? [
                            const Color(0xFF18181C),
                            const Color(0xEB18181C),
                            const Color(0x6618181C),
                            const Color(0x1418181C),
                          ]
                        : [
                            const Color(0xFFF6F7FA),
                            const Color(0xF0F6F7FA),
                            const Color(0x66F6F7FA),
                            const Color(0x00F6F7FA),
                          ],
                  ),
                ),
              ),
            ),
            // Konten teks di sisi kiri (maks 62% lebar agar tidak menabrak Momo)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    flex: 62,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (eyebrow != null) ...[
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (eyebrowDotColor != null) ...[
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: eyebrowDotColor,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                              ],
                              Flexible(
                                child: Text(
                                  eyebrow!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: context.textSoft,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                        ],
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.theme.textTheme.titleLarge?.copyWith(
                            fontSize: 19,
                            letterSpacing: -0.45,
                            height: 1.15,
                          ),
                        ),
                        if (subtitle != null && subtitle!.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            subtitle!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: context.theme.textTheme.bodySmall?.copyWith(
                              height: 1.35,
                              color: context.textSoft,
                            ),
                          ),
                        ],
                        if (trailingAction != null) ...[
                          const SizedBox(height: 8),
                          trailingAction!,
                        ],
                      ],
                    ),
                  ),
                  const Spacer(flex: 38),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
