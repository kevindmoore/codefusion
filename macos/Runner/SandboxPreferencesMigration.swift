import Foundation

/// Carries preferences over from when the app was sandboxed.
///
/// A sandboxed app keeps its UserDefaults (Flutter's SharedPreferences: the
/// Host address, project folder bookmarks, window frame) in
/// ~/Library/Containers/<bundle id>/Data/Library/Preferences. Without the
/// sandbox it reads ~/Library/Preferences instead, so on the first
/// unsandboxed launch the old values are copied across once. Keys already
/// set are kept. The Keychain (Host access token) is shared and needs no
/// copy.
enum SandboxPreferencesMigration {
  private static let doneKey = "codefusion_sandbox_prefs_migrated_v1"

  static func runOnce() {
    let defaults = UserDefaults.standard
    guard !defaults.bool(forKey: doneKey),
          let bundleId = Bundle.main.bundleIdentifier else { return }
    // Still sandboxed (an old build): nothing to move.
    if ProcessInfo.processInfo.environment["APP_SANDBOX_CONTAINER_ID"] != nil { return }
    defaults.set(true, forKey: doneKey)

    let path = NSHomeDirectory()
      + "/Library/Containers/\(bundleId)/Data/Library/Preferences/\(bundleId).plist"
    guard let old = NSDictionary(contentsOfFile: path) as? [String: Any] else { return }
    for (key, value) in old where defaults.object(forKey: key) == nil {
      defaults.set(value, forKey: key)
    }
    NSLog("CodeFusion: copied %d preferences from the sandbox container", old.count)
  }
}
