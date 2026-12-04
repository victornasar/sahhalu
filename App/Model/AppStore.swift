import AppKit
import Foundation
import Observation
import SahhaluCore
import ServiceManagement
import SwiftUI

/// The single source of truth for Sahhalu. Every change saves immediately and updates reminders.
@MainActor
@Observable
final class AppStore {
    enum MainPage: Equatable {
        case today
        case list
        case stats
        case settings
        case guide
        case routine
        case friday
    }

    static let shared = AppStore()

    private(set) var state: AppState
    private(set) var saveError: String?
    /// Which page the main notebook window is showing.
    var activePage: MainPage = .today
    /// What has been said in the current sitting. Saved with the notebook, so a relaunch or new build resumes it.
    var sitting: SittingProgress { state.sitting ?? SittingProgress(key: "") }

    @ObservationIgnored private let persistence: JSONStateStore
    @ObservationIgnored private let reminders: ReminderScheduler
    @ObservationIgnored private var activationObserver: NSObjectProtocol?

    private init() {
        let store = JSONStateStore(url: JSONStateStore.defaultURL)
        persistence = store
        reminders = ReminderScheduler()
        state = Self.loadState(store)
    }

    /// An unreadable file is moved aside, never overwritten.
    private static func loadState(_ store: JSONStateStore) -> AppState {
        do {
            var loaded = try store.load()
            // Notebooks saved before a starter update get the new starters once, then are saved.
            if loaded.upgradeStarters() {
                try? store.save(loaded)
            }
            return loaded
        } catch {
            let stamp = Int(Date.now.timeIntervalSince1970)
            let aside = store.url.deletingLastPathComponent()
                .appendingPathComponent("state-unreadable-\(stamp).json")
            try? FileManager.default.moveItem(at: store.url, to: aside)
            return AppState()
        }
    }

    // MARK: - Lifecycle

    func start() {
        applyAppearance()
        reminders.registerCategories()
        if !FileManager.default.fileExists(atPath: persistence.url.path) {
            try? persistence.save(state)
        }
        Task {
            _ = await reminders.requestAuthorization()
            reschedule()
        }
        activationObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.reschedule()
            }
        }
        reschedule()
        GlobalHotKey.shared.register {
            DuaPanelController.shared.toggle()
        }
        WakeObserver.shared.start()
        configureDefaultLaunchAtLoginIfNeeded()
    }

    private func configureDefaultLaunchAtLoginIfNeeded() {
        let key = "sahhalu.didConfigureLaunchAtLogin"
        guard !UserDefaults.standard.bool(forKey: key) else { return }
        UserDefaults.standard.set(true, forKey: key)
        if SMAppService.mainApp.status != .enabled {
            try? SMAppService.mainApp.register()
        }
    }

    // MARK: - Today

    private var calendar: Calendar { .current }

    var duaMadeToday: Bool {
        state.dua.madeDua(on: .now, calendar: calendar)
    }

    var lastDuaMadeToday: Date? {
        state.dua.lastMoment(on: .now, calendar: calendar)
    }

    var isReturningAfterGap: Bool {
        !duaMadeToday && state.dua.isReturningAfterGap(on: .now, calendar: calendar)
    }

    /// Today's computed salat times when a location is configured, or nil when using manual moment times.
    func todayPrayerSchedule(at now: Date = .now) -> PrayerSchedule? {
        guard let location = state.reminders.location else { return nil }
        return PrayerTimeCalculator.calculate(
            for: now,
            coordinate: location,
            method: state.reminders.calculationMethod,
            calendar: calendar
        )
    }

    /// The moment in effect now, and the sitting progress that belongs to it.
    private func currentSitting(at now: Date = .now) -> (moment: DayMoment, progress: SittingProgress) {
        let moment: DayMoment
        let morningStartMinutes: Int
        if let schedule = todayPrayerSchedule(at: now) {
            moment = DaySchedule.moment(
                at: now,
                prayerSchedule: schedule,
                bedtime: state.reminders.bedtime,
                calendar: calendar
            )
            morningStartMinutes = schedule.fajr.hour * 60 + schedule.fajr.minute
        } else {
            moment = DaySchedule.moment(
                at: now,
                morningStart: state.reminders.morningStart,
                eveningStart: state.reminders.eveningStart,
                bedtime: state.reminders.bedtime,
                calendar: calendar
            )
            morningStartMinutes = state.reminders.morningStart.hour * 60 + state.reminders.morningStart.minute
        }
        let key = SittingProgress.key(
            at: now,
            moment: moment,
            morningStartMinutes: morningStartMinutes,
            calendar: calendar
        )
        let progress = sitting.key == key ? sitting : SittingProgress(key: key)
        return (moment, progress)
    }

    /// What Today shows right now: the dua for this moment, its place in the sitting, and any repeat count.
    var todayPlan: TodayPlan {
        let current = currentSitting()
        return TodayPlanner.plan(items: state.duaItems, moment: current.moment, sitting: current.progress)
    }

    var featuredDua: DuaItem? {
        todayPlan.dua
    }

    /// True when Undo has something to take back: a dua made today, or a saying in progress.
    var canUndoDua: Bool {
        duaMadeToday || !currentSitting().progress.presses.isEmpty
    }

    func advanceDua() {
        let current = currentSitting()
        let nextID = TodayPlanner.nextFocus(
            after: todayPlan.dua?.id,
            items: state.duaItems,
            moment: current.moment,
            sitting: current.progress
        )
        var progress = current.progress
        progress.focus(on: nextID)
        mutate { $0.sitting = progress }
    }

    /// Counts a saying of the dua on Today. Returns true when this saying finishes the dua,
    /// which is when it is recorded as made today.
    @discardableResult
    func makeDua(at moment: Date = .now) -> Bool {
        guard let target = todayPlan.dua else { return false }
        var progress = currentSitting(at: moment).progress
        let finishes = progress.press(target, at: moment)
        mutate { state in
            state.sitting = progress
            if finishes {
                state.recordDuaMade(duaID: target.id, at: moment)
            }
        }
        return finishes
    }

    func continueWithDhikr() {
        var progress = currentSitting().progress
        progress.continuedWithDhikr = true
        mutate { $0.sitting = progress }
    }

    // MARK: - Friday hour

    /// Where the Friday hour stands now. Maghrib comes from today's prayer times, so it needs a location.
    func fridayHourStatus(at now: Date = .now) -> FridayHourStatus {
        FridayHour.status(at: now, maghrib: todayPrayerSchedule(at: now)?.maghrib, calendar: calendar)
    }

    // MARK: - Istighfar routine

    /// The routine's progress for the calendar day `now` falls on. A new day starts with none.
    private func routineProgress(at now: Date = .now) -> SittingProgress {
        let key = SittingProgress.key(at: now, moment: .routine, calendar: calendar)
        guard let saved = state.routineSitting, saved.key == key else { return SittingProgress(key: key) }
        return saved
    }

    /// The routine's next dua, in notebook order, and how far through it today is.
    var routinePlan: RoutinePlan {
        RoutinePlanner.plan(items: state.duaItems, progress: routineProgress())
    }

    var canUndoRoutine: Bool {
        !routineProgress().presses.isEmpty
    }

    /// Finishes the routine's next dua when `duaID` is that dua. Counts as a dua made, like Today.
    @discardableResult
    func makeRoutineDua(_ duaID: UUID, at moment: Date = .now) -> Bool {
        var progress = routineProgress(at: moment)
        guard let target = RoutinePlanner.plan(items: state.duaItems, progress: progress).dua,
              target.id == duaID else { return false }
        let finishes = progress.press(target, at: moment)
        mutate { state in
            state.routineSitting = progress
            if finishes {
                state.recordDuaMade(duaID: target.id, at: moment)
            }
        }
        return finishes
    }

    /// Takes back the routine's last finished dua, or the last saying of it.
    func undoRoutinePress() {
        var progress = routineProgress()
        guard let press = progress.undoLastPress() else { return }
        mutate { state in
            state.routineSitting = progress
            guard press.completedDua else { return }
            state.dua.undoLast(on: .now, calendar: calendar)
            if let index = state.duaItems.firstIndex(where: { $0.id == press.duaID }) {
                state.duaItems[index].lastMadeAt = press.previousLastMadeAt
            }
        }
    }

    func translationVisible(for duaID: UUID, defaultVisible: Bool) -> Bool {
        state.translationVisibilityOverrides[duaID] ?? defaultVisible
    }

    func setTranslationVisible(_ visible: Bool, for duaID: UUID) {
        mutate { $0.translationVisibilityOverrides[duaID] = visible }
    }

    /// Takes back the last saying. A finished dua is un-recorded; a saying in progress just steps back.
    func undoDuaToday() {
        var current = currentSitting()
        guard let press = current.progress.undoLastPress() else {
            // Nothing in this sitting to undo (for example after a sitting was reset): take back the last record for today.
            mutate { $0.dua.undoLast(on: .now, calendar: calendar) }
            return
        }
        mutate { state in
            state.sitting = current.progress
            guard press.completedDua else { return }
            state.dua.undoLast(on: .now, calendar: calendar)
            if let index = state.duaItems.firstIndex(where: { $0.id == press.duaID }) {
                state.duaItems[index].lastMadeAt = press.previousLastMadeAt
            }
        }
    }

    func setMorningStart(_ time: TimeOfDay) {
        mutate { $0.reminders.morningStart = DaySchedule.clampedMorningStart(time) }
    }

    func setEveningStart(_ time: TimeOfDay) {
        mutate { $0.reminders.eveningStart = DaySchedule.clampedEveningStart(time) }
    }

    func setBedtime(_ time: TimeOfDay) {
        mutate { $0.reminders.bedtime = DaySchedule.clampedBedtime(time) }
    }

    func setLocation(_ location: LocationCoordinate?) {
        mutate { $0.reminders.location = location }
    }

    func setCalculationMethod(_ method: PrayerCalculationMethod) {
        mutate { $0.reminders.calculationMethod = method }
    }

    func openSettingsPage() {
        activePage = .settings
        showMainWindow()
    }

    func setShowPanelOnWake(_ isEnabled: Bool) {
        mutate { $0.showPanelOnWake = isEnabled }
    }

    func setAppearance(_ appearance: AppAppearance) {
        mutate { $0.appearance = appearance }
        applyAppearance()
    }

    func applyAppearance() {
        let target: NSAppearance? = switch state.appearance {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
        NSApp.appearance = target
        for window in NSApp.windows {
            window.appearance = target
            window.invalidateShadow()
            window.contentView?.needsDisplay = true
        }
    }

    var launchAtLogin: Bool {
        SMAppService.mainApp.status == .enabled
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            saveError = error.localizedDescription
        }
    }

    // MARK: - Personal duas

    // MARK: - Reminder settings

    func setReminderEnabled(_ isEnabled: Bool) {
        mutate { $0.reminders.isEnabled = isEnabled }
    }

    func setReminderTime(index: Int, to time: TimeOfDay) {
        mutate { state in
            guard state.reminders.times.indices.contains(index) else { return }
            state.reminders.times[index] = time
        }
    }

    func addReminderTime() {
        mutate { state in
            let lastHour = state.reminders.times.map(\.hour).max() ?? 11
            state.reminders.times.append(TimeOfDay(hour: min(lastHour + 2, 22), minute: 0))
            state.reminders.times.sort()
        }
    }

    func removeReminderTime(index: Int) {
        mutate { state in
            guard state.reminders.times.indices.contains(index) else { return }
            state.reminders.times.remove(at: index)
        }
    }

    // MARK: - Notifications and windows

    func handleNotificationAction(_ action: String) {
        switch action {
        case ReminderScheduler.Action.markDone:
            makeDua()
        case ReminderScheduler.Action.snooze:
            reminders.snooze()
        default:
            showMainWindow()
        }
    }

    func showMainWindow() {
        MainWindowOpener.shared.show()
    }

    // MARK: - Saving

    private func mutate(_ change: (inout AppState) -> Void) {
        change(&state)
        save()
    }

    private func save() {
        do {
            try persistence.save(state)
            saveError = nil
        } catch {
            saveError = error.localizedDescription
        }
        reschedule()
    }

    func reschedule() {
        let plan = ReminderPlanner.plan(
            settings: state.reminders,
            duaDoneToday: duaMadeToday,
            now: .now,
            calendar: calendar
        )
        reminders.replacePlan(plan)
    }
}
