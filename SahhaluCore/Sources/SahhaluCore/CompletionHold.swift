import Foundation

/// What Today (and the routine) pin on screen for the quiet beat after a dua is finished.
///
/// The centerpiece must keep showing the dua that was just finished — at the part the user
/// finished — until the hold ends. Resetting the part to 0 during the hold makes the first
/// part flash back; advancing the live plan before the hold is pinned can let an earlier
/// dua resurface when SwiftUI interrupts an in-flight opacity transition.
public struct CompletionHold: Equatable, Sendable {
    public let dua: DuaItem
    /// Part on screen when Done was pressed. Kept for the whole beat.
    public let partIndex: Int

    public init(dua: DuaItem, partIndex: Int) {
        self.dua = dua
        self.partIndex = max(partIndex, 0)
    }

    /// Pin the finished dua before the live plan advances. Keeps the finished part.
    public static func pin(dua: DuaItem, partIndex: Int) -> CompletionHold {
        CompletionHold(dua: dua, partIndex: partIndex)
    }
}

/// Resolves what the sitting centerpiece should show during and after a completion hold.
public enum SittingCenterpiece {
    public static func displayedDua(hold: CompletionHold?, live: DuaItem?) -> DuaItem? {
        hold?.dua ?? live
    }

    public static func displayedPartIndex(hold: CompletionHold?, livePartIndex: Int) -> Int {
        hold?.partIndex ?? max(livePartIndex, 0)
    }
}

/// Mutable handoff state shared by Today and the Istighfar routine.
///
/// Views must drive finish/release through this type so the centerpiece cannot flash a
/// completed part or dua. `beginFinish` pins first and never resets `partIndex`; only
/// `endFinish` clears the hold and returns the part index to 0.
public struct CompletionBeat: Equatable, Sendable {
    public var hold: CompletionHold?
    public var partIndex: Int
    public var completedAt: Date?

    public init(hold: CompletionHold? = nil, partIndex: Int = 0, completedAt: Date? = nil) {
        self.hold = hold
        self.partIndex = max(partIndex, 0)
        self.completedAt = completedAt
    }

    public var isHolding: Bool { hold != nil || completedAt != nil }

    public func displayedDua(live: DuaItem?) -> DuaItem? {
        SittingCenterpiece.displayedDua(hold: hold, live: live)
    }

    public func displayedPartIndex() -> Int {
        SittingCenterpiece.displayedPartIndex(hold: hold, livePartIndex: partIndex)
    }

    /// Pin the finished dua/part before the caller advances live progress.
    /// Returns false when a beat is already in progress.
    @discardableResult
    public mutating func beginFinish(dua: DuaItem, at moment: Date = .now) -> Bool {
        guard !isHolding else { return false }
        hold = CompletionHold.pin(dua: dua, partIndex: partIndex)
        completedAt = moment
        return true
    }

    /// End the beat and show the next live dua from part 0.
    public mutating func endFinish() {
        hold = nil
        completedAt = nil
        partIndex = 0
    }

    public mutating func cancel() {
        hold = nil
        completedAt = nil
    }
}
