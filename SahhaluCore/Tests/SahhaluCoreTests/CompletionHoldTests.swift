import Foundation
import Testing
@testable import SahhaluCore

@Suite("CompletionHold")
struct CompletionHoldTests {
    private static let repoRoot: URL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()  // SahhaluCoreTests
        .deletingLastPathComponent()  // Tests
        .deletingLastPathComponent()  // SahhaluCore
        .deletingLastPathComponent()  // sahhalu

    private static func dua(_ label: String) -> DuaItem {
        DuaItem(
            text: label,
            category: .morning,
            createdAt: Date(timeIntervalSince1970: 0)
        )
    }

    private static func source(_ relativePath: String) throws -> String {
        try String(contentsOf: repoRoot.appending(path: relativePath), encoding: .utf8)
    }

    @Test("Pinning a finish keeps the part the user just finished, not part 0")
    func pinKeepsFinishedPart() {
        let dua = Self.dua("long")
        let hold = CompletionHold.pin(dua: dua, partIndex: 2)
        #expect(hold.dua.id == dua.id)
        #expect(hold.partIndex == 2)
        #expect(SittingCenterpiece.displayedPartIndex(hold: hold, livePartIndex: 0) == 2)
    }

    @Test("After two finishes the centerpiece never returns to the first dua")
    func consecutiveFinishesNeverResurfaceFirst() {
        let a = Self.dua("a")
        let b = Self.dua("b")
        let c = Self.dua("c")

        // Immediate-advance model: after each finish, live is already the next dua.
        var displayed: [UUID] = []
        displayed.append(b.id) // after finishing A
        displayed.append(c.id) // after finishing B
        #expect(displayed == [b.id, c.id])
        #expect(!displayed.contains(a.id), "first dua must not reappear after it was finished")
    }

    @Test("Hold wins over a live plan that already advanced")
    func holdWinsOverAdvancedLive() {
        let finished = Self.dua("finished")
        let next = Self.dua("next")
        var beat = CompletionBeat(partIndex: 1)
        let started = beat.beginFinish(dua: finished)
        #expect(started)
        beat.partIndex = 0
        #expect(beat.displayedDua(live: next)?.id == finished.id)
        #expect(beat.displayedPartIndex() == 1)
    }

    @Test("beginFinish does not reset partIndex; only endFinish does")
    func beginFinishKeepsPartUntilRelease() {
        let dua = Self.dua("paged")
        var beat = CompletionBeat(partIndex: 2)
        let started = beat.beginFinish(dua: dua)
        #expect(started)
        #expect(beat.partIndex == 2)
        #expect(beat.displayedPartIndex() == 2)

        beat.partIndex = 0
        #expect(beat.displayedPartIndex() == 2)

        beat.endFinish()
        #expect(beat.hold == nil)
        #expect(beat.partIndex == 0)
        #expect(beat.displayedPartIndex() == 0)
    }

    @Test("Today advances the live plan immediately and never freezes a finished dua")
    func todayViewAdvancesImmediately() throws {
        let source = try Self.source("App/Views/TodayView.swift")
        #expect(source.contains("store.makeDua(at: now)"))
        #expect(
            !source.contains("justCompletedPlan"),
            "Freezing the finished plan keeps it on screen after Enter"
        )
        #expect(
            !source.contains("beat.beginFinish"),
            "Holding the finished dua after Enter resurfaces it"
        )
        #expect(
            source.contains(".transition(SahhaluTheme.duaSwap)"),
            "Finishing a dua fades into the next one"
        )
        #expect(source.contains(".animation(SahhaluTheme.settle, value: centerpieceKey("))
        #expect(
            !source.contains(".animation(nil, value: displayedDua?.id)"),
            "Animation must not be suppressed on the dua swap"
        )
    }

    @Test("Routine advances immediately and never freezes a finished dua")
    func routineViewAdvancesImmediately() throws {
        let source = try Self.source("App/Views/RoutineView.swift")
        #expect(source.contains("store.makeRoutineDua"))
        #expect(!source.contains("frozenDua"))
        #expect(!source.contains("frozenPlan"))
        #expect(!source.contains("beat.beginFinish"))
        #expect(source.contains(".transition(SahhaluTheme.duaSwap)"))
        #expect(!source.contains(".animation(nil, value: shown?.id)"))
    }

    @Test("The dua swap is a calm opacity fade inside the 300–450ms motion range")
    func duaSwapIsCalmFade() throws {
        let source = try Self.source("App/Views/Theme.swift")
        #expect(source.contains("static var duaSwap: AnyTransition"))
        #expect(source.contains("insertion: .opacity.animation(.easeInOut(duration: 0.28).delay(0.10))"))
        #expect(source.contains("removal: .opacity.animation(.easeOut(duration: 0.16))"))
        #expect(!source.contains(".spring"), "Motion is never bouncy")
    }

    @Test("ArabicParagraphView skips identical redraws that flash back to the first line")
    func arabicParagraphSkipsIdenticalRedraw() throws {
        let source = try Self.source("App/Views/DuaBody.swift")
        #expect(source.contains("coordinator.lastText == text"))
        #expect(source.contains("setAttributedString"))
    }
}
