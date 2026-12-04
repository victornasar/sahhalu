import Foundation

/// User-selected appearance override for Sahhalu.
public enum AppAppearance: String, Codable, CaseIterable, Equatable, Sendable {
    case system = "System"
    case light = "Light"
    case dark = "Dark"

    public var label: String { rawValue }
}

/// Everything Sahhalu saves.
public struct AppState: Codable, Equatable, Sendable {
    public var dua: DuaLog
    public var duaItems: [DuaItem]
    public var reminders: ReminderSettings
    /// When true, gently shows the dua panel when the Mac wakes or unlocks (subject to cooldown).
    public var showPanelOnWake: Bool
    /// User-selected appearance (System, Light, or Dark).
    public var appearance: AppAppearance
    /// Which starter set this notebook has received. Nil means saved before versioning (set 1 only).
    public var starterVersion: Int?
    /// The current sitting's progress, so a relaunch or new build resumes where you left off.
    public var sitting: SittingProgress?
    /// Today's Istighfar routine progress. Keyed by calendar day, so it starts fresh each new day.
    public var routineSitting: SittingProgress?
    /// Per-dua translation visibility overrides (toggled with T on long duas).
    public var translationVisibilityOverrides: [UUID: Bool]

    public init(
        dua: DuaLog = DuaLog(),
        duaItems: [DuaItem] = StarterDuas.initial(),
        reminders: ReminderSettings = ReminderSettings(),
        showPanelOnWake: Bool = true,
        appearance: AppAppearance = .system,
        starterVersion: Int? = StarterDuas.currentVersion,
        translationVisibilityOverrides: [UUID: Bool] = [:],
        routineSitting: SittingProgress? = nil
    ) {
        self.dua = dua
        self.duaItems = duaItems
        self.reminders = reminders
        self.showPanelOnWake = showPanelOnWake
        self.appearance = appearance
        self.starterVersion = starterVersion
        self.translationVisibilityOverrides = translationVisibilityOverrides
        self.routineSitting = routineSitting
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        dua = try container.decode(DuaLog.self, forKey: .dua)
        duaItems = try container.decode([DuaItem].self, forKey: .duaItems)
        reminders = try container.decode(ReminderSettings.self, forKey: .reminders)
        showPanelOnWake = try container.decodeIfPresent(Bool.self, forKey: .showPanelOnWake) ?? false
        appearance = try container.decodeIfPresent(AppAppearance.self, forKey: .appearance) ?? .system
        starterVersion = try container.decodeIfPresent(Int.self, forKey: .starterVersion)
        sitting = try container.decodeIfPresent(SittingProgress.self, forKey: .sitting)
        routineSitting = try container.decodeIfPresent(SittingProgress.self, forKey: .routineSitting)
        translationVisibilityOverrides = try container.decodeIfPresent([UUID: Bool].self, forKey: .translationVisibilityOverrides) ?? [:]
    }

    /// Adds starters introduced since this notebook was saved, and refreshes unedited starters from the catalogue.
    /// Starters the user deleted are not restored; edited duas (no longer starters) are never overwritten.
    /// Returns true when anything changed, so the caller can save.
    @discardableResult
    public mutating func upgradeStarters(createdAt: Date = .now) -> Bool {
        var changed = false
        let version = starterVersion ?? 1
        if version < StarterDuas.currentVersion {
            let present = Set(duaItems.map(\.id))
            let added = StarterDuas.introduced(after: version, createdAt: createdAt)
                .filter { !present.contains($0.id) }
            duaItems += added
            starterVersion = StarterDuas.currentVersion
            changed = true
        }

        // Starters the user has not edited track the catalogue, so wording and virtues stay current.
        let catalog = Dictionary(
            uniqueKeysWithValues: StarterDuas.initial(createdAt: createdAt).map { ($0.id, $0) }
        )
        for index in duaItems.indices where duaItems[index].isStarter {
            guard let reference = catalog[duaItems[index].id] else { continue }
            var refreshed = reference
            refreshed.createdAt = duaItems[index].createdAt
            refreshed.lastMadeAt = duaItems[index].lastMadeAt
            if refreshed != duaItems[index] {
                duaItems[index] = refreshed
                changed = true
            }
        }
        return changed
    }

    /// Duas ordered so the one made longest ago (or never made) comes first, mixing personal and starter duas.
    public func orderedDuasForRotation() -> [DuaItem] {
        DuaRotation.ordered(duaItems)
    }

    /// Picks the dua you haven't made in the longest time.
    public func featuredDua() -> DuaItem? {
        orderedDuasForRotation().first
    }

    /// Returns the next dua in rotation order after `currentID`, wrapping around to the start.
    public func nextDua(after currentID: UUID?) -> DuaItem? {
        let ordered = orderedDuasForRotation()
        guard !ordered.isEmpty else { return nil }
        guard let currentID, let idx = ordered.firstIndex(where: { $0.id == currentID }) else {
            return ordered.first
        }
        return ordered[(idx + 1) % ordered.count]
    }

    /// Records a dua moment and updates `lastMadeAt` on the made dua so it moves to the back of the rotation.
    public mutating func recordDuaMade(duaID: UUID?, at moment: Date = .now) {
        dua.record(at: moment)
        if let duaID, let index = duaItems.firstIndex(where: { $0.id == duaID }) {
            duaItems[index].lastMadeAt = moment
        }
    }
}

/// Decides whether the wake/unlock panel should appear, respecting a quiet cooldown.
public enum WakeTrigger {
    public static let defaultCooldown: TimeInterval = 3 * 60 * 60

    public static func shouldShow(
        isEnabled: Bool,
        lastShownAt: Date?,
        now: Date,
        cooldown: TimeInterval = defaultCooldown
    ) -> Bool {
        guard isEnabled else { return false }
        guard let lastShownAt else { return true }
        return now.timeIntervalSince(lastShownAt) >= cooldown
    }
}

/// Reads and writes `AppState` as a JSON file. Writes are atomic.
public struct JSONStateStore: Sendable {
    public let url: URL

    public init(url: URL) {
        self.url = url
    }

    public static var defaultURL: URL {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return support
            .appendingPathComponent("Sahhalu", isDirectory: true)
            .appendingPathComponent("state.json")
    }

    /// Returns a fresh state (with starter duas) when no file exists. Throws if the file exists but cannot be decoded.
    public func load() throws -> AppState {
        guard FileManager.default.fileExists(atPath: url.path) else { return AppState() }
        let data = try Data(contentsOf: url)
        return try Self.decoder.decode(AppState.self, from: data)
    }

    public func save(_ state: AppState) throws {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let data = try Self.encoder.encode(state)
        try data.write(to: url, options: .atomic)
    }

    private static var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }

    private static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
