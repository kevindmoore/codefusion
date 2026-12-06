import 'package:codefusion/features/settings/connect_scan_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('pinching out zooms in, pinching in zooms out, within range', () {
    expect(ConnectScanScreen.pinchZoom(0, 1), 0);
    expect(ConnectScanScreen.pinchZoom(0, 2), 0.5);
    expect(ConnectScanScreen.pinchZoom(0.5, 2), 1.0);
    expect(ConnectScanScreen.pinchZoom(0.5, 0.5), 0.25);
    expect(ConnectScanScreen.pinchZoom(0.1, 0.2), 0.0);
    expect(ConnectScanScreen.pinchZoom(0.9, 5), 1.0);
  });
}
