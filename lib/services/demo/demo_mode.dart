import 'package:codefusion/app/app.dart';
import 'package:codefusion/app/di.dart';

/// Opens the demo: a sample workspace with a pretend Host, so the phone app
/// can be tried without a Mac. It stays on across launches until [leaveDemo].
Future<void> enterDemo() async {
  await switchHost(demo: true);
  AppRestarter.restart();
}

/// Back to the real Host: the paired Mac, or the pairing screen.
Future<void> leaveDemo() async {
  await switchHost(demo: false);
  AppRestarter.restart();
}
