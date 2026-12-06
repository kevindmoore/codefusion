import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  private static let frameAutosaveKey = "CodeFusionMainWindow"
  private var activeSecurityScopedUrls: [String: URL] = [:]

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    self.contentViewController = flutterViewController
    self.titleVisibility = .hidden
    self.minSize = NSSize(width: 960, height: 640)

    if !self.setFrameUsingName(Self.frameAutosaveKey) {
      let screenFrame = (self.screen ?? NSScreen.main)?.visibleFrame
        ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
      let width = min(1440.0, screenFrame.width * 0.92)
      let height = min(920.0, screenFrame.height * 0.92)
      let originX = screenFrame.midX - (width / 2.0)
      let originY = screenFrame.midY - (height / 2.0)
      self.setFrame(
        NSRect(x: originX, y: originY, width: width, height: height),
        display: true
      )
    }
    self.setFrameAutosaveName(Self.frameAutosaveKey)

    // Paint the app's dark surface instead of black until Flutter draws,
    // and cover the view with a splash that Dart removes after its first
    // frame (see lib/services/native_splash.dart).
    self.backgroundColor = SplashOverlayView.background
    flutterViewController.backgroundColor = SplashOverlayView.background
    let splash = SplashOverlayView(frame: flutterViewController.view.bounds)
    splash.autoresizingMask = [.width, .height]
    flutterViewController.view.addSubview(splash)

    RegisterGeneratedPlugins(registry: flutterViewController)
    registerBookmarkChannel(controller: flutterViewController)
    registerSplashChannel(controller: flutterViewController, splash: splash)

    super.awakeFromNib()
  }

  private func registerSplashChannel(
    controller: FlutterViewController,
    splash: SplashOverlayView
  ) {
    let channel = FlutterMethodChannel(
      name: "codefusion/splash",
      binaryMessenger: controller.engine.binaryMessenger
    )
    channel.setMethodCallHandler { call, result in
      if call.method == "hide" {
        splash.dismiss()
        result(nil)
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
    // Never leave the app covered if Dart fails to start.
    DispatchQueue.main.asyncAfter(deadline: .now() + 20) { splash.dismiss() }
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

/// Startup splash shown over the Flutter view until Dart has drawn its
/// first frame: the app icon, name and a spinner on the dark surface.
final class SplashOverlayView: NSView {
  /// Matches the dark theme's surface (AppTheme.dark, 0xFF0A0B0D).
  static let background = NSColor(
    srgbRed: 0x0A / 255.0, green: 0x0B / 255.0, blue: 0x0D / 255.0, alpha: 1
  )

  private var dismissed = false

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    wantsLayer = true
    layer?.backgroundColor = Self.background.cgColor

    let icon = NSImageView(image: NSApp.applicationIconImage)
    icon.imageScaling = .scaleProportionallyUpOrDown
    let title = NSTextField(labelWithString: "CodeFusion")
    title.font = .systemFont(ofSize: 22, weight: .semibold)
    title.textColor = NSColor(white: 0.92, alpha: 1)
    let spinner = NSProgressIndicator()
    spinner.style = .spinning
    spinner.controlSize = .small
    spinner.appearance = NSAppearance(named: .darkAqua)
    spinner.startAnimation(nil)

    let stack = NSStackView(views: [icon, title, spinner])
    stack.orientation = .vertical
    stack.alignment = .centerX
    stack.spacing = 14
    stack.translatesAutoresizingMaskIntoConstraints = false
    addSubview(stack)
    NSLayoutConstraint.activate([
      icon.widthAnchor.constraint(equalToConstant: 112),
      icon.heightAnchor.constraint(equalToConstant: 112),
      stack.centerXAnchor.constraint(equalTo: centerXAnchor),
      stack.centerYAnchor.constraint(equalTo: centerYAnchor),
    ])
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) is not supported")
  }

  /// Fades out and removes the splash; safe to call more than once.
  func dismiss() {
    guard !dismissed else { return }
    dismissed = true
    NSAnimationContext.runAnimationGroup({ context in
      context.duration = 0.25
      animator().alphaValue = 0
    }, completionHandler: { [weak self] in
      self?.removeFromSuperview()
    })
  }
}
