import AppKit
import SwiftUI

/// The menu bar icon. Always on screen, so it also registers how to open the main window.
struct MenuBarLabel: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Image(nsImage: Brand.menuBarIcon)
            .onAppear {
                MainWindowOpener.shared.open = { openWindow(id: "main") }
            }
    }
}

struct MenuBarContent: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        DuaPanelView(
            showMenuFooter: true,
            onDismiss: { dismiss() }
        )
    }
}
