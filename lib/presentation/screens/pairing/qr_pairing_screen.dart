import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'package:speetab/core/theme/app_colors.dart';
import 'package:speetab/core/theme/app_text_styles.dart';
import 'package:speetab/core/pairing/pairing_client.dart';
import 'package:speetab/core/pairing/pairing_session.dart';
import 'package:speetab/routing/app_router.dart';

class QRPairingScreen extends StatefulWidget {
  const QRPairingScreen({super.key});

  @override
  State<QRPairingScreen> createState() => _QRPairingScreenState();
}

class _QRPairingScreenState extends State<QRPairingScreen> with WidgetsBindingObserver {
  final MobileScannerController _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    facing: CameraFacing.back,
    formats: const [BarcodeFormat.qrCode],
  );

  String? _lastScannedCode;
  PairingPayload? _payload;
  String _pin = '';
  bool _pairing = false;
  String? _resultMessage;
  bool? _resultSuccess;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
        unawaited(_controller.stop());
        break;
      case AppLifecycleState.resumed:
        unawaited(_controller.start());
        break;
      default:
        break;
    }
  }

  void _handleDetection(BarcodeCapture capture) {
    for (final barcode in capture.barcodes) {
      final value = barcode.rawValue;
      if (value == null || value.isEmpty || value == _lastScannedCode) {
        continue;
      }

      PairingPayload? parsed;
      try {
        parsed = PairingPayload.fromQr(value);
      } catch (_) {
        _showSnack('Invalid QR code. Please try again.');
        continue;
      }

      setState(() {
        _lastScannedCode = value;
        _payload = parsed;
        _resultMessage = null;
        _resultSuccess = null;
      });
      PairingSession.instance.save(parsed);
      _showSnack('Code detected. Enter the PIN shown on desktop to pair.');
      break;
    }
  }

  Future<void> _startPairing() async {
    if (_payload == null) {
      _showSnack('Scan the QR code first.');
      return;
    }
    if (_pin.length != 6) {
      _showSnack('Enter the 6-digit PIN shown on desktop.');
      return;
    }

    setState(() {
      _pairing = true;
      _resultMessage = null;
      _resultSuccess = null;
    });

    final client = PairingClient(payload: _payload!, deviceName: 'SpeeTap Mobile');
    final result = await client.pair(_pin);

    setState(() {
      _pairing = false;
      _resultMessage = result.message;
      _resultSuccess = result.success;
    });

    _showSnack(result.message);

    if (result.success && mounted) {
      // Navigate to deck after a short delay
      Future.delayed(const Duration(milliseconds: 300), () {
        if (mounted) AppRouter.toDeck(context);
      });
    }
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF1A2036), AppColors.background],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.arrow_back_ios_new_rounded),
                ),
                const SizedBox(height: 12),
                Text('Scan QR Code', style: AppTextStyles.hero.copyWith(fontSize: 32)),
                const SizedBox(height: 8),
                Text(
                  'Point your camera at the code displayed on your SpeeTap desktop app.',
                  style: AppTextStyles.body,
                ),
                const SizedBox(height: 32),
                Expanded(
                  child: Center(
                    child: Container(
                      width: 280,
                      height: 280,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(32),
                        border: Border.all(color: AppColors.stroke, width: 2),
                        gradient: const LinearGradient(
                          colors: [Color(0xFF101527), Color(0xFF111627)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: AppColors.cardShadow,
                            blurRadius: 35,
                            offset: Offset(0, 28),
                            spreadRadius: -16,
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(30),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            MobileScanner(
                              controller: _controller,
                              onDetect: _handleDetection,
                              errorBuilder: (context, error, child) {
                                return _ScannerStatus(
                                  icon: Icons.videocam_off_rounded,
                                  title: 'Camera unavailable',
                                  description: _mapScannerError(error),
                                );
                              },
                              placeholderBuilder: (context, child) => const _ScannerStatus(
                                icon: Icons.hourglass_top_rounded,
                                title: 'Starting camera',
                                description: 'Initializing preview…',
                              ),
                            ),
                            const IgnorePointer(child: _ScannerOverlay()),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (_lastScannedCode != null) ...[
                  const SizedBox(height: 16),
                  TextField(
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    decoration: const InputDecoration(
                      labelText: 'Enter PIN from desktop',
                      counterText: '',
                    ),
                    onChanged: (v) => setState(() => _pin = v.trim()),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _pairing ? null : _startPairing,
                      child: _pairing
                          ? const SizedBox(
                              height: 22,
                              width: 22,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Pair now'),
                    ),
                  ),
                  if (_resultMessage != null) ...[
                    const SizedBox(height: 10),
                    _PairingStatusBanner(
                      success: _resultSuccess ?? false,
                      message: _resultMessage!,
                    ),
                  ],
                ],
                const SizedBox(height: 24),
                Row(
                  children: [
                    const Icon(Icons.info_outline_rounded, color: AppColors.secondary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Align the QR code within the neon frame to start pairing instantly.',
                        style: AppTextStyles.body,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Manual code entry will be available soon.'),
                        ),
                      );
                    },
                    child: const Text('Enter code manually'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _mapScannerError(MobileScannerException error) {
    switch (error.errorCode) {
      case MobileScannerErrorCode.permissionDenied:
        return 'Camera permission was denied. Please allow camera access in settings and try again.';
      case MobileScannerErrorCode.controllerUninitialized:
        return 'The camera preview is not ready yet. Restart the scan.';
      default:
        return 'Something went wrong while opening the camera (${error.errorCode.name}).';
    }
  }
}

class _ScannerOverlay extends StatelessWidget {
  const _ScannerOverlay();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _FramePainter(),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Colors.black.withValues(alpha: 0.25),
              Colors.transparent,
              Colors.black.withValues(alpha: 0.25),
            ],
            stops: const [0, 0.5, 1],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
      ),
    );
  }
}

class _PairingStatusBanner extends StatelessWidget {
  const _PairingStatusBanner({
    required this.success,
    required this.message,
  });

  final bool success;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: success ? AppColors.secondary.withValues(alpha: 0.2) : AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: success ? AppColors.secondary : AppColors.stroke,
        ),
      ),
      child: Row(
        children: [
          Icon(
            success ? Icons.check_circle_rounded : Icons.error_outline_rounded,
            color: success ? AppColors.secondary : Colors.white70,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: AppTextStyles.body,
            ),
          ),
        ],
      ),
    );
  }
}

class _ScannerStatus extends StatelessWidget {
  const _ScannerStatus({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xFF101527),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 48, color: Colors.white70),
              const SizedBox(height: 12),
              Text(title, style: AppTextStyles.hero.copyWith(fontSize: 20)),
              const SizedBox(height: 6),
              Text(
                description,
                style: AppTextStyles.body,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FramePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const double radius = 26;
    const double strokeWidth = 4;
    final rect = Offset.zero & size;
    final paint = Paint()
      ..color = AppColors.secondary
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          rect.deflate(strokeWidth),
          const Radius.circular(radius),
        ),
      );

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
