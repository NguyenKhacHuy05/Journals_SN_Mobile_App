import 'dart:ui';
import 'package:flutter/material.dart';

/// 1. Chữ chuyển sắc (Gradient) kèm bóng đổ nhẹ cho Tiêu đề chính & Lời chào
class GradientGlassText extends StatelessWidget {
  final String text;
  final TextStyle style;
  final List<Color> colors;
  final int? maxLines;
  final TextOverflow? overflow;

  const GradientGlassText(
    this.text, {
    super.key,
    required this.style,
    this.colors = const [Colors.white, Color(0xFFBAE6FD)],
    this.maxLines,
    this.overflow,
  });

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (bounds) => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: colors,
      ).createShader(Rect.fromLTWH(0, 0, bounds.width, bounds.height)),
      child: Text(
        text,
        maxLines: maxLines,
        overflow: overflow,
        style: style.copyWith(
          shadows: [
            Shadow(
              color: colors.last.withOpacity(0.35),
              blurRadius: 12,
              offset: const Offset(0, 2),
            ),
          ],
        ),
      ),
    );
  }
}

/// 2. Số liệu thống kê nổi bật: có phát sáng nhẹ (Glow) + căn thẳng hàng chữ số
class GlowingStatText extends StatelessWidget {
  final String value;
  final Color glowColor;
  final double fontSize;

  const GlowingStatText({
    super.key,
    required this.value,
    required this.glowColor,
    this.fontSize = 20,
  });

  @override
  Widget build(BuildContext context) {
    return Text(
      value,
      style: TextStyle(
        color: Colors.white,
        fontSize: fontSize,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.4,
        fontFeatures: const [FontFeature.tabularFigures()],
        shadows: [
          Shadow(
            color: glowColor.withOpacity(0.75),
            blurRadius: 14,
          ),
          Shadow(
            color: Colors.black.withOpacity(0.45),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
    );
  }
}

/// 3. Tiêu đề phân mục có vạch sáng dẫn hướng bên trái
class GlassSectionHeader extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color accentColor;
  final Widget? trailing;

  const GlassSectionHeader({
    super.key,
    required this.title,
    required this.icon,
    required this.accentColor,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 18,
          decoration: BoxDecoration(
            color: accentColor,
            borderRadius: BorderRadius.circular(4),
            boxShadow: [
              BoxShadow(
                color: accentColor.withOpacity(0.7),
                blurRadius: 8,
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Icon(icon, color: accentColor, size: 19),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              color: Colors.white,
              fontSize: 16.5,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.2,
              shadows: [
                Shadow(
                  color: Colors.black.withOpacity(0.35),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}