import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Semantic color tokens & category palettes for EventSphere's design system.
class AppPalette {
  static const Color obsidian = Color(0xFF07080D);
  static const Color obsidianSurface = Color(0xFF10131C);
  static const Color obsidianElevated = Color(0xFF171B27);
  static const Color obsidianBorder = Color(0x18FFFFFF);

  static const Color alabaster = Color(0xFFF5F6FA);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightElevated = Color(0xFFF0F2F8);
  static const Color lightBorder = Color(0xFFE4E7F2);

  static const Color violet = Color(0xFF7C6BFF);
  static const Color violetDeep = Color(0xFF5B4BFF);
  static const Color iris = Color(0xFFA78BFA);
  static const Color mint = Color(0xFF2DD4BF);
  static const Color emerald = Color(0xFF10B981);
  static const Color amber = Color(0xFFF59E0B);
  static const Color coral = Color(0xFFFB7185);
  static const Color crimson = Color(0xFFEF4444);
  static const Color sky = Color(0xFF38BDF8);

  static List<Color> categoryGradient(String category) {
    switch (category.trim().toLowerCase()) {
      case 'conference':
        return const [Color(0xFF4F46E5), Color(0xFF7C3AED), Color(0xFF0EA5E9)];
      case 'workshop':
        return const [Color(0xFF0F766E), Color(0xFF10B981), Color(0xFF06B6D4)];
      case 'meetup':
        return const [Color(0xFFEA580C), Color(0xFFF59E0B), Color(0xFFEC4899)];
      case 'social':
        return const [Color(0xFFDB2777), Color(0xFF9333EA), Color(0xFFF43F5E)];
      default:
        return const [Color(0xFF3730A3), Color(0xFF6D28D9), Color(0xFF14B8A6)];
    }
  }

  static Color statusColor(String status) => switch (status.toLowerCase()) {
        'confirmed' || 'ready' || 'open' => emerald,
        'checked_in' => mint,
        'pending' => amber,
        'waitlisted' || 'retryable' => const Color(0xFFF97316),
        'rejected' || 'cancelled' || 'failed' || 'closed' => crimson,
        _ => const Color(0xFF94A3B8),
      };

  static LinearGradient primaryGradient(bool isDark) => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: isDark
            ? const [Color(0xFF7C6BFF), Color(0xFF5B4BFF), Color(0xFF2DD4BF)]
            : const [Color(0xFF5B4BFF), Color(0xFF7C3AED)],
      );
}

/// Slowly breathing aurora mesh background for hero and auth canvases.
class AmbientMeshBackground extends StatefulWidget {
  final Widget child;
  final double intensity;
  final bool showArtwork;

  const AmbientMeshBackground({
    super.key,
    required this.child,
    this.intensity = 1.0,
    this.showArtwork = false,
  });

  @override
  State<AmbientMeshBackground> createState() => _AmbientMeshBackgroundState();
}

class _AmbientMeshBackgroundState extends State<AmbientMeshBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 14),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final base = isDark ? AppPalette.obsidian : AppPalette.alabaster;

    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: base),
        if (widget.showArtwork)
          Opacity(
            opacity: isDark ? 0.38 : 0.12,
            child: Image.asset(
              'assets/images/auth_bg.png',
              fit: BoxFit.cover,
            ),
          ),
        RepaintBoundary(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final t = _controller.value * 2 * math.pi;
              final dx1 = math.sin(t) * 0.22;
              final dy1 = math.cos(t * 0.8) * 0.18;
              final dx2 = math.cos(t * 0.9) * 0.25;
              final dy2 = math.sin(t * 1.1) * 0.2;
              final alphaScale = (isDark ? 0.34 : 0.16) * widget.intensity;

              return Stack(
                fit: StackFit.expand,
                children: [
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: Alignment(-0.75 + dx1, -0.8 + dy1),
                          radius: 1.15,
                          colors: [
                            AppPalette.violet.withValues(alpha: alphaScale),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: Alignment(0.85 + dx2, 0.75 + dy2),
                          radius: 1.1,
                          colors: [
                            AppPalette.mint.withValues(alpha: alphaScale * 0.75),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: Alignment(0.65 - dx1, -0.55 + dy2),
                          radius: 0.9,
                          colors: [
                            AppPalette.coral.withValues(alpha: alphaScale * 0.45),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        widget.child,
      ],
    );
  }
}

/// Frosted glass panel with specular rim border.
class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final double blur;
  final Color? color;
  final Border? border;

  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.borderRadius = 24,
    this.blur = 18,
    this.color,
    this.border,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fillColor = color ??
        (isDark
            ? AppPalette.obsidianSurface.withValues(alpha: 0.78)
            : Colors.white.withValues(alpha: 0.88));
    final rimColor = isDark
        ? Colors.white.withValues(alpha: 0.09)
        : Colors.black.withValues(alpha: 0.06);

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: fillColor,
            borderRadius: BorderRadius.circular(borderRadius),
            border: border ?? Border.all(color: rimColor, width: 1),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.06),
                blurRadius: 28,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Tactile micro-interaction press scale wrapper.
class TactileScale extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double pressedScale;

  const TactileScale({
    super.key,
    required this.child,
    this.onTap,
    this.pressedScale = 0.975,
  });

  @override
  State<TactileScale> createState() => _TactileScaleState();
}

class _TactileScaleState extends State<TactileScale> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.onTap == null ? null : (_) => setState(() => _pressed = true),
      onTapUp: widget.onTap == null ? null : (_) => setState(() => _pressed = false),
      onTapCancel: widget.onTap == null ? null : () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? widget.pressedScale : 1.0,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

/// Choreographed fade + upward slide entrance with optional stagger delay.
class StaggeredEntrance extends StatefulWidget {
  final Widget child;
  final int index;
  final Duration baseDelay;
  final Duration duration;
  final double offsetY;

  const StaggeredEntrance({
    super.key,
    required this.child,
    this.index = 0,
    this.baseDelay = const Duration(milliseconds: 55),
    this.duration = const Duration(milliseconds: 420),
    this.offsetY = 18,
  });

  @override
  State<StaggeredEntrance> createState() => _StaggeredEntranceState();
}

class _StaggeredEntranceState extends State<StaggeredEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    final curve = CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);
    _opacity = Tween<double>(begin: 0, end: 1).animate(curve);
    _slide = Tween<Offset>(
      begin: Offset(0, widget.offsetY),
      end: Offset.zero,
    ).animate(curve);

    final delayMs = (widget.index.clamp(0, 10)) * widget.baseDelay.inMilliseconds;
    if (delayMs == 0) {
      _controller.forward();
    } else {
      Future.delayed(Duration(milliseconds: delayMs), () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Opacity(
          opacity: _opacity.value,
          child: Transform.translate(
            offset: _slide.value,
            child: child,
          ),
        );
      },
      child: widget.child,
    );
  }
}

/// Signature luminous gradient CTA button with tactile feedback & spinner.
class GradientButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final IconData? icon;
  final double height;
  final double borderRadius;
  final List<Color>? colors;

  const GradientButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.icon,
    this.height = 54,
    this.borderRadius = 16,
    this.colors,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final enabled = onPressed != null && !isLoading;
    final gradColors = colors ??
        (isDark
            ? const [Color(0xFF7C6BFF), Color(0xFF5B4BFF)]
            : const [Color(0xFF5B4BFF), Color(0xFF7C3AED)]);

    return TactileScale(
      onTap: enabled ? onPressed : null,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 180),
        opacity: enabled ? 1.0 : 0.45,
        child: Container(
          height: height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(borderRadius),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: enabled
                  ? gradColors
                  : [Colors.grey.shade600, Colors.grey.shade700],
            ),
            boxShadow: enabled
                ? [
                    BoxShadow(
                      color: gradColors.first.withValues(alpha: 0.36),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ]
                : null,
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: enabled ? onPressed : null,
              borderRadius: BorderRadius.circular(borderRadius),
              child: Center(
                child: isLoading
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: Colors.white,
                        ),
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (icon != null) ...[
                            Icon(icon, color: Colors.white, size: 19),
                            const SizedBox(width: 8),
                          ],
                          Text(
                            label,
                            style: GoogleFonts.plusJakartaSans(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Glowing status pill with optional live dot.
class StatusPill extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;
  final bool showDot;
  final bool solid;

  const StatusPill({
    super.key,
    required this.label,
    required this.color,
    this.icon,
    this.showDot = false,
    this.solid = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: solid ? color : color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: solid ? Colors.transparent : color.withValues(alpha: 0.35),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: solid ? Colors.white : color,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: color.withValues(alpha: 0.7),
                    blurRadius: 6,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
          ],
          if (icon != null) ...[
            Icon(icon, size: 13, color: solid ? Colors.white : color),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: GoogleFonts.spaceGrotesk(
              color: solid ? Colors.white : color,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.7,
            ),
          ),
        ],
      ),
    );
  }
}

/// Editorial category artwork banner blending rich procedural gradients with subtle texture.
class EventVisualBanner extends StatelessWidget {
  final String category;
  final double height;
  final Widget? child;
  final BorderRadius? borderRadius;

  const EventVisualBanner({
    super.key,
    required this.category,
    required this.height,
    this.child,
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.categoryGradient(category);
    return ClipRRect(
      borderRadius: borderRadius ?? BorderRadius.zero,
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [palette[0], palette[1]],
                ),
              ),
            ),
            Opacity(
              opacity: 0.24,
              child: Image.asset(
                'assets/images/auth_bg.png',
                fit: BoxFit.cover,
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0.85, -0.75),
                  radius: 1.0,
                  colors: [
                    palette[2].withValues(alpha: 0.65),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
            CustomPaint(painter: _SubtleGridPainter()),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.08),
                    Colors.black.withValues(alpha: 0.62),
                  ],
                ),
              ),
            ),
            if (child != null) child!,
          ],
        ),
      ),
    );
  }
}

class _SubtleGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.06)
      ..strokeWidth = 0.7;
    const step = 28.0;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Rolling animated number display for KPI cards and counters.
class AnimatedCounter extends StatelessWidget {
  final num value;
  final String suffix;
  final TextStyle? style;
  final int decimals;

  const AnimatedCounter({
    super.key,
    required this.value,
    this.suffix = '',
    this.style,
    this.decimals = 0,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      tween: Tween<double>(begin: 0, end: value.toDouble()),
      builder: (context, animatedValue, _) {
        final formatted = decimals == 0
            ? animatedValue.round().toString()
            : animatedValue.toStringAsFixed(decimals);
        return Text('$formatted$suffix', style: style);
      },
    );
  }
}

/// Perforated boarding-pass ticket clipper with side semi-circular notches.
class TicketNotchClipper extends CustomClipper<Path> {
  final double notchRadius;
  final double notchPositionFraction;
  final double cornerRadius;

  const TicketNotchClipper({
    this.notchRadius = 14,
    this.notchPositionFraction = 0.34,
    this.cornerRadius = 24,
  });

  @override
  Path getClip(Size size) {
    final notchY = size.height * notchPositionFraction;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, 0, size.width, size.height),
          Radius.circular(cornerRadius),
        ),
      );
    final leftNotch = Path()
      ..addOval(Rect.fromCircle(center: Offset(0, notchY), radius: notchRadius));
    final rightNotch = Path()
      ..addOval(
        Rect.fromCircle(center: Offset(size.width, notchY), radius: notchRadius),
      );
    final withoutLeft = Path.combine(PathOperation.difference, path, leftNotch);
    return Path.combine(PathOperation.difference, withoutLeft, rightNotch);
  }

  @override
  bool shouldReclip(covariant TicketNotchClipper oldClipper) =>
      oldClipper.notchRadius != notchRadius ||
      oldClipper.notchPositionFraction != notchPositionFraction ||
      oldClipper.cornerRadius != cornerRadius;
}

/// Horizontal dashed tear-line for boarding pass tickets.
class DashedDivider extends StatelessWidget {
  final Color? color;

  const DashedDivider({super.key, this.color});

  @override
  Widget build(BuildContext context) {
    final dashColor =
        color ?? Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.16);
    return LayoutBuilder(
      builder: (context, constraints) {
        const dashWidth = 6.0;
        const dashSpace = 5.0;
        final count = (constraints.maxWidth / (dashWidth + dashSpace)).floor();
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(
            count.clamp(1, 200),
            (_) => Container(width: dashWidth, height: 1.2, color: dashColor),
          ),
        );
      },
    );
  }
}

/// Subtle animated holographic light sweep across ticket headers.
class HolographicSheen extends StatefulWidget {
  final Widget child;

  const HolographicSheen({super.key, required this.child});

  @override
  State<HolographicSheen> createState() => _HolographicSheenState();
}

class _HolographicSheenState extends State<HolographicSheen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3400),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                final slide = -1.6 + (_controller.value * 3.2);
                return DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment(slide - 0.5, -1),
                      end: Alignment(slide + 0.5, 1),
                      colors: [
                        Colors.transparent,
                        Colors.white.withValues(alpha: 0.14),
                        Colors.transparent,
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

/// Frosted circular icon button for app bars and hero overlays.
class GlassIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final Color? iconColor;
  final bool active;

  const GlassIconButton({
    super.key,
    required this.icon,
    this.onPressed,
    this.tooltip,
    this.iconColor,
    this.active = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = active
        ? AppPalette.violet.withValues(alpha: 0.22)
        : (isDark
            ? Colors.white.withValues(alpha: 0.08)
            : Colors.black.withValues(alpha: 0.05));
    final border = active
        ? AppPalette.violet.withValues(alpha: 0.5)
        : (isDark
            ? Colors.white.withValues(alpha: 0.12)
            : Colors.black.withValues(alpha: 0.08));

    return Tooltip(
      message: tooltip ?? '',
      child: TactileScale(
        onTap: onPressed,
        pressedScale: 0.92,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: border),
          ),
          child: Icon(
            icon,
            size: 19,
            color: iconColor ??
                (active
                    ? AppPalette.violet
                    : Theme.of(context).colorScheme.onSurface),
          ),
        ),
      ),
    );
  }
}

/// Official EventSphere brand mark badge with obsidian specular rim & glow.
class BrandLogoBadge extends StatelessWidget {
  final double size;
  final double? borderRadius;
  final bool circular;
  final double glowIntensity;

  const BrandLogoBadge({
    super.key,
    this.size = 44,
    this.borderRadius,
    this.circular = false,
    this.glowIntensity = 0.42,
  });

  @override
  Widget build(BuildContext context) {
    final radius = circular ? size / 2 : (borderRadius ?? size * 0.28);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: circular ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circular ? null : BorderRadius.circular(radius),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.16),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: AppPalette.violet.withValues(alpha: glowIntensity),
            blurRadius: size * 0.42,
            offset: Offset(0, size * 0.1),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Image.asset(
          'assets/images/app_logo.png',
          fit: BoxFit.cover,
        ),
      ),
    );
  }
}
