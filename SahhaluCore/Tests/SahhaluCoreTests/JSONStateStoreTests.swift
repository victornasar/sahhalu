import Foundation
import Testing
@testable import SahhaluCore

@Suite("JSONStateStore")
struct JSONStateStoreTests {
    private func tempURL() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("sahhalu-tests-\(UUID().uuidString)")
            .appendingPathComponent("state.json")
    }

    @Test("A missing file loads as a fresh state with starter duas")
    func missingFileIsFreshWithStarters() throws {
        let store = JSONStateStore(url: tempURL())
        let state = try store.load()
        #expect(state.duaItems.count == StarterDuas.initial().count)
        #expect(state.starterVersion == StarterDuas.currentVersion)
        #expect(state.duaItems.first?.isStarter == true)
        #expect(state.duaItems.first?.arabic.contains("سَهْلَ") == true)
    }

    @Test("Saved state round-trips")
    func roundTrip() throws {
        let url = tempURL()
        let store = JSONStateStore(url: url)

        var state = AppState()
        state.dua.record(at: Date(timeIntervalSince1970: 1_700_000_100))
        state.duaItems.insert(
            DuaItem(title: "Ease", text: "O Allah, make this day easy.", createdAt: Date(timeIntervalSince1970: 1_700_000_200)),
            at: 0
        )

        try store.save(state)
        let loaded = try store.load()

        #expect(loaded == state)
    }

    @Test("An unreadable file throws instead of silently replacing data")
    func corruptFileThrows() throws {
        let url = tempURL()
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: url)

        #expect(throws: (any Error).self) {
            try JSONStateStore(url: url).load()
        }
    }
}
