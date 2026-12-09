import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    // A small panel: Server and App cards, Start/Stop All, and a status line.
    var windowFrame = self.frame
    windowFrame.size = NSSize(width: 440, height: 390)
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)
    self.minSize = NSSize(width: 400, height: 360)
    self.title = "CodeFusion Control"

    RegisterGeneratedPlugins(registry: flutterViewController)

    super.awakeFromNib()
  }
}
