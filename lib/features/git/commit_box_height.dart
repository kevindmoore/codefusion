import 'package:shared_preferences/shared_preferences.dart';

/// The commit message box's height the user dragged to, kept on this device.
/// Null means it sizes itself to the message.
class CommitBoxHeight {
  const CommitBoxHeight._();

  static const preference = 'git.commitBoxHeight';

  static Future<double?> load() async {
    try {
      return (await SharedPreferences.getInstance()).getDouble(preference);
    } catch (_) {
      return null;
    }
  }

  static Future<void> save(double? height) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      height == null
          ? await prefs.remove(preference)
          : await prefs.setDouble(preference, height);
    } catch (_) {
      // Only the remembered size is lost.
    }
  }
}
