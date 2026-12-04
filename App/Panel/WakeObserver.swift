import AppKit
import Foundation
import SahhaluCore

/// Gently shows the dua panel when the Mac wakes or unlocks, at most once per cooldown window.
@MainActor
final class WakeObserver {
    static let shared = WakeObserver()

    private var wakeObserver: NSObjectProtocol?
    private var unlockObserver: NSObjectProtocol?
    private var lastShownAt: Date?

    func start() {
        guard wakeObserver == nil else { return }

        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.handleWakeOrUnlock()
            }
        }

        unlockObserver = DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("com.apple.screenIsUnlocked"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.handleWakeOrUnlock()
            }
        }
    }

    private func handleWakeOrUnlock() {
        let store = AppStore.shared
        let now = Date.now
        guard WakeTrigger.shouldShow(
            isEnabled: store.state.showPanelOnWake,
            lastShownAt: lastShownAt,
            now: now
        ) else { return }

        lastShownAt = now
        // Small pause so the desktop settles after unlock before the panel appears.
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.5))
            DuaPanelController.shared.show(autoDismissAfter: 12, stealFocus: false)
        }
    }
}
