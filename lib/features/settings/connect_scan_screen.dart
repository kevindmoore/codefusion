import 'package:codefusion/app/platform_info.dart';
import 'package:codefusion/services/connect_link.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// Full-screen camera view that reads the Host's "Connect phone" QR code and
/// returns its [ConnectLink]. Other QR codes are ignored with a hint.
class ConnectScanScreen extends StatefulWidget {
  const ConnectScanScreen({super.key});

  /// Zoom after a pinch that changed finger distance by [scale], starting
  /// from [startZoom]. Doubling the distance adds half the zoom range.
  static double pinchZoom(double startZoom, double scale) =>
      (startZoom + (scale - 1) * 0.5).clamp(0.0, 1.0);

  @override
  State<ConnectScanScreen> createState() => _ConnectScanScreenState();
}

class _ConnectScanScreenState extends State<ConnectScanScreen> {
  final _controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
    // Android can zoom in by itself when the code is small in the frame.
    autoZoom: true,
  );
  bool _done = false;
  String? _hint;

  /// Camera zoom, 0 (none) to 1 (the camera's maximum).
  double _zoom = 0;
  double _pinchStartZoom = 0;

  void _setZoom(double zoom) {
    final next = zoom.clamp(0.0, 1.0);
    if (next == _zoom) return;
    setState(() => _zoom = next);
    _controller.setZoomScale(next).catchError((Object _) {});
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_done) return;
    for (final code in capture.barcodes) {
      final raw = code.rawValue;
      if (raw == null) continue;
      final link = ConnectLink.tryParse(raw);
      if (link != null) {
        _done = true;
        Navigator.of(context).pop(link);
        return;
      }
    }
    setState(
      () => _hint =
          'That is not a CodeFusion connect code. On your ${PlatformInfo.computer}, open '
          'Settings → Connect phone → Show QR code.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan connect code')),
      body: Stack(
        children: [
          GestureDetector(
            // Pinch to zoom: spreading two fingers to twice their distance
            // adds half the zoom range.
            onScaleStart: (_) => _pinchStartZoom = _zoom,
            onScaleUpdate: (d) {
              if (d.pointerCount < 2) return;
              _setZoom(ConnectScanScreen.pinchZoom(_pinchStartZoom, d.scale));
            },
            child: MobileScanner(
              controller: _controller,
              onDetect: _onDetect,
              errorBuilder: (context, error) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    error.errorCode == MobileScannerErrorCode.permissionDenied
                        ? 'Camera access is off. Allow the camera for '
                              'CodeFusion in Settings, or type the address '
                              'and token by hand.'
                        : 'The camera could not start. Type the address and '
                              'token by hand instead.',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 24,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _hint ??
                      'Point the camera at the QR code on your ${PlatformInfo.computer}. Pinch or '
                          'use the slider to zoom in.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    shadows: [Shadow(blurRadius: 6)],
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Zoom out',
                      color: Colors.white,
                      icon: const Icon(Icons.zoom_out),
                      onPressed: () => _setZoom(_zoom - 0.1),
                    ),
                    Expanded(
                      child: Slider(
                        key: const ValueKey('scan-zoom'),
                        value: _zoom,
                        onChanged: _setZoom,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Zoom in',
                      color: Colors.white,
                      icon: const Icon(Icons.zoom_in),
                      onPressed: () => _setZoom(_zoom + 0.1),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
