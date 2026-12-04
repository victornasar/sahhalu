import AppKit
import SwiftUI

/// Floating non-activating panel for the global hotkey (`⌃⌥Space`) and wake/unlock trigger.
@MainActor
final class DuaPanelController: NSObject, NSWindowDelegate {
    static let shared = DuaPanelController()

    private var panel: FloatingDuaPanel?
    private var autoDismissTask: Task<Void, Never>?

    var isVisible: Bool {
        panel?.isVisible == true
    }

    func toggle() {
        if isVisible {
            close()
        } else {
            show(autoDismissAfter: nil, stealFocus: true)
        }
    }

    func show(autoDismissAfter seconds: TimeInterval? = nil, stealFocus: Bool = true) {
        autoDismissTask?.cancel()
        autoDismissTask = nil

        let panel = makeOrReusePanel()
        positionPanel(panel)

        if stealFocus {
            NSApp.activate(ignoringOtherApps: false)
            panel.makeKeyAndOrderFront(nil)
        } else {
            panel.orderFront(nil)
        }

        if let seconds {
            autoDismissTask = Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(seconds))
                guard !Task.isCancelled else { return }
                self?.close()
            }
        }
    }

    func cancelAutoDismiss() {
        autoDismissTask?.cancel()
        autoDismissTask = nil
    }

    func close() {
        autoDismissTask?.cancel()
        autoDismissTask = nil
        panel?.orderOut(nil)
    }

    // MARK: - NSWindowDelegate

    func windowDidResignKey(_ notification: Notification) {
        close()
    }

    // MARK: - Panel setup

    private func makeOrReusePanel() -> FloatingDuaPanel {
        if let existing = panel {
            return existing
        }

        let content = DuaPanelView(
            showMenuFooter: false,
            onUserInteraction: { [weak self] in self?.cancelAutoDismiss() },
            onDismiss: { [weak self] in self?.close() }
        )
        .environment(AppStore.shared)
        .background(SahhaluTheme.paper)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(SahhaluTheme.hairline, lineWidth: 1)
        )

        let hosting = NSHostingController(rootView: content)
        let panel = FloatingDuaPanel(
            contentRect: NSRect(x: 0, y: 0, width: 380, height: 260),
            styleMask: [.nonactivatingPanel, .borderless, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        panel.contentViewController = hosting
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isMovableByWindowBackground = true
        panel.delegate = self

        self.panel = panel
        return panel
    }

    private func positionPanel(_ panel: NSPanel) {
        guard let screen = NSScreen.main ?? NSScreen.screens.first else { return }
        let frame = screen.visibleFrame
        let size = panel.contentView?.fittingSize ?? NSSize(width: 380, height: 240)
        let width = max(size.width, 380)
        let height = max(size.height, 220)
        let x = frame.midX - width / 2
        let y = frame.maxY - height - 64
        panel.setFrame(NSRect(x: x, y: y, width: width, height: height), display: true)
    }
}

private final class FloatingDuaPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func cancelOperation(_ sender: Any?) {
        DuaPanelController.shared.close()
    }
}
