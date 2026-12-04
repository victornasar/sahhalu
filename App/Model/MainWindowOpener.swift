import AppKit

/// Opens the main window from places that have no SwiftUI environment (Dock reopen, notifications).
/// `MenuBarLabel` is always on screen, so it registers the open action at launch.
@MainActor
final class MainWindowOpener {
    static let shared = MainWindowOpener()

    var open: (() -> Void)?

    func show() {
        NSApp.activate()
        open?()
    }
}
