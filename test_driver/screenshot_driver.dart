import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

String _fileNameFor(String screenshotName, [Map<String, Object?>? args]) {
  final dynamic customFileName = args?['fileName'];
  if (customFileName is String && customFileName.trim().isNotEmpty) {
    return customFileName.endsWith('.png') ? customFileName : '$customFileName.png';
  }
  return '$screenshotName.png';
}

Future<void> main() async {
  final String outputRoot =
      Platform.environment['SCREENSHOT_OUTPUT_DIR'] ?? Directory.current.path;
  final String platform = Platform.environment['SCREENSHOT_PLATFORM'] ?? 'unknown_platform';
  final String deviceSlug = Platform.environment['SCREENSHOT_DEVICE_SLUG'] ?? 'unknown_device';

  final Directory outputDir = Directory('$outputRoot/$platform/$deviceSlug')
    ..createSync(recursive: true);

  await integrationDriver(
    onScreenshot: (String screenshotName, List<int> screenshotBytes,
        [Map<String, Object?>? args]) async {
      final File image = File('${outputDir.path}/${_fileNameFor(screenshotName, args)}');
      image.writeAsBytesSync(screenshotBytes);
      return true;
    },
    writeResponseOnFailure: true,
  );
}
