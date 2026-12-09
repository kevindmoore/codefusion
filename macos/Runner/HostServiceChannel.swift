import Cocoa
import FlutterMacOS
import ServiceManagement

/// Native side of lib/services/host_service_channel.dart: the "Start Host
/// when you log in" item and stopping the Host the app started when it
/// quits.
///
/// The login item is a LaunchAgent in the app bundle
/// (Contents/Library/LaunchAgents/com.mastertechsoftware.codefusion.host.plist,
/// copied there by scripts/embed_host.sh) registered with SMAppService,
/// which needs macOS 13. On older systems the status is "unsupported" and
/// the app hides the toggle.
final class HostServiceChannel {
  static let shared = HostServiceChannel()
  static let agentPlistName = "com.mastertechsoftware.codefusion.host.plist"

  /// The Host process to stop on quit ("keep running" off), set by Dart.
  private var stopOnQuitPid: pid_t?

  func register(controller: FlutterViewController) {
    // "Keep CodeFusion Host running after you quit" off: stop the Host this
    // app started. Otherwise the detached Host keeps running.
    NotificationCenter.default.addObserver(
      forName: NSApplication.willTerminateNotification,
      object: nil,
      queue: .main
    ) { [weak self] _ in
      self?.stopHostIfNeeded()
    }
    let channel = FlutterMethodChannel(
      name: "codefusion/host_service",
      binaryMessenger: controller.engine.binaryMessenger
    )
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else {
        result(nil)
        return
      }
      switch call.method {
      case "loginItemStatus":
        result(self.loginItemStatus())
      case "registerLoginItem":
        result(self.setLoginItem(enabled: true))
      case "unregisterLoginItem":
        result(self.setLoginItem(enabled: false))
      case "openLoginItemsSettings":
        if #available(macOS 13.0, *) {
          SMAppService.openSystemSettingsLoginItems()
        }
        result(nil)
      case "setStopOnQuitPid":
        let args = call.arguments as? [String: Any]
        if let pid = args?["pid"] as? Int, pid > 0 {
          self.stopOnQuitPid = pid_t(pid)
        } else {
          self.stopOnQuitPid = nil
        }
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  func stopHostIfNeeded() {
    guard let pid = stopOnQuitPid else { return }
    stopOnQuitPid = nil
    // The Host may have exited and its pid been reused by another program:
    // only signal a process that still runs the bundled Host.
    guard Self.isBundledHost(pid) else { return }
    kill(pid, SIGTERM)
  }

  /// Whether [pid] runs an executable named codefusion_host.
  static func isBundledHost(_ pid: pid_t) -> Bool {
    var buffer = [CChar](repeating: 0, count: 4 * Int(MAXPATHLEN))
    let length = proc_pidpath(pid, &buffer, UInt32(buffer.count))
    guard length > 0 else { return false }
    let path = String(cString: buffer)
    return (path as NSString).lastPathComponent == "codefusion_host"
  }

  private func loginItemStatus() -> String {
    guard #available(macOS 13.0, *) else { return "unsupported" }
    return Self.describe(SMAppService.agent(plistName: Self.agentPlistName).status)
  }

  private func setLoginItem(enabled: Bool) -> Any {
    guard #available(macOS 13.0, *) else { return "unsupported" }
    let service = SMAppService.agent(plistName: Self.agentPlistName)
    do {
      if enabled {
        try service.register()
      } else {
        try service.unregister()
      }
    } catch {
      // Unregistering an item that isn't registered is not a failure.
      if !enabled && service.status == .notRegistered {
        return Self.describe(service.status)
      }
      return FlutterError(
        code: "login_item_failed",
        message: error.localizedDescription,
        details: nil
      )
    }
    return Self.describe(service.status)
  }

  @available(macOS 13.0, *)
  private static func describe(_ status: SMAppService.Status) -> String {
    switch status {
    case .enabled: return "enabled"
    case .requiresApproval: return "requiresApproval"
    case .notRegistered: return "notRegistered"
    case .notFound: return "notFound"
    @unknown default: return "unsupported"
    }
  }
}
