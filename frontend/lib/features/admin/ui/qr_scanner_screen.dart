import 'dart:ui';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:frontend/core/api_client.dart';
import 'package:frontend/features/admin/services/admin_service.dart';
import 'package:frontend/shared/widgets/animated_toast.dart';
import 'package:frontend/shared/widgets/motion_primitives.dart';

class QRScannerScreen extends StatefulWidget {
  final String eventId;

  const QRScannerScreen({super.key, required this.eventId});

  @override
  State<QRScannerScreen> createState() => _QRScannerScreenState();
}

class _QRScannerScreenState extends State<QRScannerScreen>
    with SingleTickerProviderStateMixin {
  final MobileScannerController _scannerController = MobileScannerController();
  late final AnimationController _laserController;
  bool _isProcessing = false;
  bool _torchOn = false;
  bool? _lastResultSuccess;
  String? _lastResultTitle;
  String? _lastResultMessage;

  @override
  void initState() {
    super.initState();
    _laserController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _laserController.dispose();
    _scannerController.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) async {
    if (_isProcessing) return;

    final List<Barcode> barcodes = capture.barcodes;
    for (final barcode in barcodes) {
      if (barcode.rawValue != null) {
        await _processCheckin(barcode.rawValue!);
        break;
      }
    }
  }

  Future<void> _processCheckin(String ticketPayload) async {
    if (_isProcessing) return;
    setState(() {
      _isProcessing = true;
      _lastResultSuccess = null;
      _lastResultTitle = null;
      _lastResultMessage = null;
    });

    try {
      final apiClient = ApiClient();
      final adminService = AdminService(apiClient.dio);
      await adminService.checkinAttendee(widget.eventId, ticketPayload);

      if (!mounted) return;
      setState(() {
        _lastResultSuccess = true;
        _lastResultTitle = 'VALID PASS • CHECKED IN';
        _lastResultMessage = 'Attendee verified and checked in successfully.';
      });
      AnimatedToast.show(
        context,
        message: 'Check-in verified & recorded!',
        isError: false,
      );
      Future.delayed(const Duration(seconds: 2), () {
        if (mounted) {
          setState(() {
            _isProcessing = false;
            _lastResultSuccess = null;
            _lastResultTitle = null;
            _lastResultMessage = null;
          });
        }
      });
    } catch (e) {
      if (!mounted) return;
      String errorMsg = 'Invalid or revoked ticket';
      if (e is DioException && e.error is ApiException) {
        errorMsg = (e.error as ApiException).message;
      } else if (e is ApiException) {
        errorMsg = e.message;
      }
      setState(() {
        _lastResultSuccess = false;
        _lastResultTitle = 'INVALID / REVOKED PASS';
        _lastResultMessage = errorMsg;
      });
      AnimatedToast.show(context, message: errorMsg, isError: true);
      Future.delayed(const Duration(milliseconds: 2200), () {
        if (mounted) {
          setState(() {
            _isProcessing = false;
            _lastResultSuccess = null;
            _lastResultTitle = null;
            _lastResultMessage = null;
          });
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _scannerController,
            onDetect: _onDetect,
          ),

          // Futuristic Viewfinder Overlay with Animated Laser
          IgnorePointer(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final frameSize =
                    (constraints.biggest.shortestSide * 0.68).clamp(220.0, 300.0);
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    CustomPaint(
                      painter: _ScannerMaskPainter(frameSize: frameSize),
                    ),
                    Center(
                      child: SizedBox(
                        width: frameSize,
                        height: frameSize,
                        child: Stack(
                          children: [
                            CustomPaint(
                              size: Size(frameSize, frameSize),
                              painter: _CornerBracketsPainter(
                                color: _isProcessing
                                    ? AppPalette.emerald
                                    : AppPalette.mint,
                              ),
                            ),
                            if (!_isProcessing)
                              AnimatedBuilder(
                                animation: _laserController,
                                builder: (context, _) {
                                  final y = 14 +
                                      (_laserController.value * (frameSize - 28));
                                  return Positioned(
                                    top: y,
                                    left: 14,
                                    right: 14,
                                    child: Container(
                                      height: 2.5,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(999),
                                        gradient: const LinearGradient(
                                          colors: [
                                            Colors.transparent,
                                            AppPalette.mint,
                                            AppPalette.violet,
                                            Colors.transparent,
                                          ],
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: AppPalette.mint
                                                .withValues(alpha: 0.7),
                                            blurRadius: 12,
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),

          // Top Frosted Controls
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Align(
                alignment: Alignment.topCenter,
                child: Row(
                  children: [
                    GlassIconButton(
                      icon: Icons.arrow_back_rounded,
                      iconColor: Colors.white,
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Verify Event Pass',
                        style: GoogleFonts.plusJakartaSans(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    GlassIconButton(
                      icon: _torchOn
                          ? Icons.flash_on_rounded
                          : Icons.flash_off_rounded,
                      iconColor: _torchOn ? AppPalette.amber : Colors.white,
                      active: _torchOn,
                      tooltip: 'Toggle flash',
                      onPressed: () {
                        setState(() => _torchOn = !_torchOn);
                        _scannerController.toggleTorch();
                      },
                    ),
                    const SizedBox(width: 8),
                    GlassIconButton(
                      icon: Icons.cameraswitch_rounded,
                      iconColor: Colors.white,
                      tooltip: 'Switch camera',
                      onPressed: () => _scannerController.switchCamera(),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Processing / Verification Result Overlay
          if (_isProcessing)
            BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
              child: Container(
                color: Colors.black.withValues(alpha: 0.5),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 28),
                    child: GlassCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 28,
                        vertical: 24,
                      ),
                      border: _lastResultSuccess == null
                          ? null
                          : Border.all(
                              color: (_lastResultSuccess!
                                      ? AppPalette.emerald
                                      : AppPalette.crimson)
                                  .withValues(alpha: 0.7),
                              width: 1.5,
                            ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_lastResultSuccess == null) ...[
                            const CircularProgressIndicator(
                              color: AppPalette.mint,
                            ),
                            const SizedBox(height: 14),
                            Text(
                              'Validating signature...',
                              style: GoogleFonts.spaceGrotesk(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ] else ...[
                            Container(
                              width: 64,
                              height: 64,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: (_lastResultSuccess!
                                        ? AppPalette.emerald
                                        : AppPalette.crimson)
                                    .withValues(alpha: 0.2),
                              ),
                              child: Icon(
                                _lastResultSuccess!
                                    ? Icons.verified_rounded
                                    : Icons.block_rounded,
                                size: 36,
                                color: _lastResultSuccess!
                                    ? AppPalette.emerald
                                    : AppPalette.crimson,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              _lastResultTitle ?? '',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.spaceGrotesk(
                                color: _lastResultSuccess!
                                    ? AppPalette.emerald
                                    : AppPalette.crimson,
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.8,
                              ),
                            ),
                            if (_lastResultMessage != null) ...[
                              const SizedBox(height: 6),
                              Text(
                                _lastResultMessage!,
                                textAlign: TextAlign.center,
                                style: GoogleFonts.plusJakartaSans(
                                  color: Colors.white.withValues(alpha: 0.88),
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),

          // Bottom Instruction Pill
          Positioned(
            bottom: 32,
            left: 24,
            right: 24,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.16),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.verified_user_rounded,
                            color: AppPalette.mint,
                            size: 20,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Align the complete EventSphere QR pass inside the frame. Raw registration IDs are not accepted.',
                              style: GoogleFonts.plusJakartaSans(
                                color: Colors.white.withValues(alpha: 0.92),
                                fontSize: 12.5,
                                height: 1.35,
                              ),
                            ),
                          ),
                        ],
                      ),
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

class _ScannerMaskPainter extends CustomPainter {
  final double frameSize;
  const _ScannerMaskPainter({required this.frameSize});

  @override
  void paint(Canvas canvas, Size size) {
    final overlay = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height));
    final cutout = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(size.width / 2, size.height / 2),
            width: frameSize,
            height: frameSize,
          ),
          const Radius.circular(24),
        ),
      );
    final path = Path.combine(PathOperation.difference, overlay, cutout);
    canvas.drawPath(path, Paint()..color = Colors.black.withValues(alpha: 0.56));
  }

  @override
  bool shouldRepaint(covariant _ScannerMaskPainter oldDelegate) =>
      oldDelegate.frameSize != frameSize;
}

class _CornerBracketsPainter extends CustomPainter {
  final Color color;
  const _CornerBracketsPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 3.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    const len = 30.0;
    const r = 20.0;
    final w = size.width;
    final h = size.height;

    // Top-left
    canvas.drawPath(
      Path()
        ..moveTo(0, len)
        ..lineTo(0, r)
        ..quadraticBezierTo(0, 0, r, 0)
        ..lineTo(len, 0),
      paint,
    );
    // Top-right
    canvas.drawPath(
      Path()
        ..moveTo(w - len, 0)
        ..lineTo(w - r, 0)
        ..quadraticBezierTo(w, 0, w, r)
        ..lineTo(w, len),
      paint,
    );
    // Bottom-left
    canvas.drawPath(
      Path()
        ..moveTo(0, h - len)
        ..lineTo(0, h - r)
        ..quadraticBezierTo(0, h, r, h)
        ..lineTo(len, h),
      paint,
    );
    // Bottom-right
    canvas.drawPath(
      Path()
        ..moveTo(w - len, h)
        ..lineTo(w - r, h)
        ..quadraticBezierTo(w, h, w, h - r)
        ..lineTo(w, h - len),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _CornerBracketsPainter oldDelegate) =>
      oldDelegate.color != color;
}
