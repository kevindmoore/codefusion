import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  private var activeSecurityScopedUrls: [String: URL] = [:]

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)
    registerBookmarkChannel(controller: flutterViewController)

    super.awakeFromNib()
  }

  private func registerBookmarkChannel(controller: FlutterViewController) {
    let channel = FlutterMethodChannel(
      name: "codefusion/macos_bookmarks",
      binaryMessenger: controller.engine.binaryMessenger
    )
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else {
        result(nil)
        return
      }
      let args = call.arguments as? [String: Any]
      switch call.method {
      case "createBookmark":
        guard let path = args?["path"] as? String, !path.isEmpty else {
          result(FlutterError(code: "invalid_args", message: "Missing path", details: nil))
          return
        }
        do {
          let url = URL(fileURLWithPath: path)
          let data = try url.bookmarkData(
            options: .withSecurityScope,
            includingResourceValuesForKeys: nil,
            relativeTo: nil
          )
          result(data.base64EncodedString())
        } catch {
          result(FlutterError(code: "bookmark_create_failed", message: error.localizedDescription, details: nil))
        }
      case "startAccessingBookmark":
        guard let encoded = args?["bookmark"] as? String,
              let data = Data(base64Encoded: encoded) else {
          result(FlutterError(code: "invalid_args", message: "Invalid bookmark data", details: nil))
          return
        }
        do {
          var isStale = false
          let url = try URL(
            resolvingBookmarkData: data,
            options: .withSecurityScope,
            relativeTo: nil,
            bookmarkDataIsStale: &isStale
          )
          let started = self.activeSecurityScopedUrls[url.path] != nil
            || url.startAccessingSecurityScopedResource()
          if started {
            self.activeSecurityScopedUrls[url.path] = url
          }
          var response: [String: Any] = [
            "path": url.path,
            "started": started,
            "stale": isStale,
          ]
          if isStale,
             let refreshed = try? url.bookmarkData(
               options: .withSecurityScope,
               includingResourceValuesForKeys: nil,
               relativeTo: nil
             ) {
            response["bookmark"] = refreshed.base64EncodedString()
          }
          result(response)
        } catch {
          result(FlutterError(code: "bookmark_resolve_failed", message: error.localizedDescription, details: nil))
        }
      case "stopAccessingPath":
        if let path = args?["path"] as? String,
           let url = self.activeSecurityScopedUrls.removeValue(forKey: path) {
          url.stopAccessingSecurityScopedResource()
        }
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
}
