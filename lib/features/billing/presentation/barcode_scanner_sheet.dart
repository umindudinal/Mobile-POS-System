import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../../core/theme/app_theme.dart';

class BarcodeScannerSheet extends StatefulWidget {
  const BarcodeScannerSheet({super.key});

  @override
  State<BarcodeScannerSheet> createState() => _BarcodeScannerSheetState();
}

class _BarcodeScannerSheetState extends State<BarcodeScannerSheet> {
  final MobileScannerController _controller = MobileScannerController();
  bool _hasScanned = false;
  bool _torchOn = false;
  // On Web, mobile_scanner mirrors desktop/front webcams with scaleX(-1).
  // Flipping horizontally by default on Web restores the normal non-mirrored view.
  bool _flipHorizontal = kIsWeb;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _toggleTorch() async {
    try {
      await _controller.toggleTorch();
      if (mounted) {
        setState(() => _torchOn = !_torchOn);
      }
    } catch (_) {
      // Torch is unavailable on some webcams / web browsers
    }
  }

  @override
  Widget build(BuildContext context) {
    final sheetHeight =
        (MediaQuery.sizeOf(context).height * 0.62).clamp(360.0, 540.0);

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: SizedBox(
        height: sheetHeight,
        child: Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: const Color(0xFF111815),
            foregroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            automaticallyImplyLeading: false,
            title: const Row(
              children: [
                Icon(
                  Icons.qr_code_scanner_rounded,
                  color: Color(0xFF4ADE80),
                  size: 20,
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Scan Barcode',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              if (kIsWeb)
                IconButton(
                  icon: Icon(
                    Icons.flip_rounded,
                    color: _flipHorizontal
                        ? const Color(0xFF4ADE80)
                        : Colors.white70,
                  ),
                  tooltip: 'Flip Camera View',
                  onPressed: () {
                    setState(() => _flipHorizontal = !_flipHorizontal);
                  },
                ),
              if (!kIsWeb)
                IconButton(
                  icon: Icon(
                    _torchOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
                    color: _torchOn ? Colors.amber : Colors.white70,
                  ),
                  tooltip: 'Toggle Flash',
                  onPressed: _toggleTorch,
                ),
              IconButton(
                icon: const Icon(
                  Icons.cameraswitch_outlined,
                  color: Colors.white70,
                ),
                tooltip: 'Switch Camera',
                onPressed: () => _controller.switchCamera(),
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded, color: Colors.white),
                tooltip: 'Close',
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          body: Stack(
            fit: StackFit.expand,
            children: [
              Transform.flip(
                flipX: _flipHorizontal,
                child: MobileScanner(
                  controller: _controller,
                  onDetect: (capture) {
                    if (_hasScanned) return;
                    final barcode = capture.barcodes.firstOrNull?.rawValue;
                    if (barcode != null && barcode.isNotEmpty) {
                      _hasScanned = true;
                      Navigator.pop(context, barcode);
                    }
                  },
                ),
              ),
              // Viewfinder frame overlay
              Center(
                child: Container(
                  width: 260,
                  height: 150,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: const Color(0xFF4ADE80),
                      width: 2.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.primaryGreen.withValues(alpha: 0.25),
                        blurRadius: 16,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 24,
                right: 24,
                bottom: 24,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: const Text(
                      'Barcode එක කොටුව ඇතුළට අල්ලන්න',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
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
}
