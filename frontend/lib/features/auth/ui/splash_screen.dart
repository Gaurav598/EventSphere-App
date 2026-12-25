import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:frontend/shared/widgets/motion_primitives.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _orbitController;

  @override
  void initState() {
    super.initState();
    _orbitController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat();
  }

  @override
  void dispose() {
    _orbitController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: AmbientMeshBackground(
        intensity: 1.25,
        showArtwork: true,
        child: Center(
          child: StaggeredEntrance(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 112,
                  height: 112,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      AnimatedBuilder(
                        animation: _orbitController,
                        builder: (context, _) {
                          return Transform.rotate(
                            angle: _orbitController.value * 2 * math.pi,
                            child: Container(
                              width: 108,
                              height: 108,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: SweepGradient(
                                  colors: [
                                    AppPalette.violet,
                                    AppPalette.mint,
                                    AppPalette.coral.withValues(alpha: 0.4),
                                    Colors.transparent,
                                    AppPalette.violet,
                                  ],
                                ),
                              ),
                              padding: const EdgeInsets.all(2.5),
                              child: Container(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: theme.scaffoldBackgroundColor,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                      const BrandLogoBadge(
                        size: 86,
                        circular: true,
                        glowIntensity: 0.52,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 28),
                Text(
                  'EventSphere',
                  style: theme.textTheme.displaySmall?.copyWith(
                    letterSpacing: -1.1,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'LIVE EXPERIENCES, ELEVATED',
                  style: GoogleFonts.spaceGrotesk(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 3.0,
                    color: AppPalette.mint,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
