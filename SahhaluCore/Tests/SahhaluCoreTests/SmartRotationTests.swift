import Foundation
import Testing
@testable import SahhaluCore

@Suite("SmartRotation")
struct SmartRotationTests {
    @Test("Featured dua picks the one made longest ago, with never-made duas first")
    func leastRecentlyMadeComesFirst() {
        let t1 = Date(timeIntervalSince1970: 1_700_000_000)
        let t2 = Date(timeIntervalSince1970: 1_700_003_600)
        let a = DuaItem(text: "First", createdAt: t1, lastMadeAt: t2)
        let b = DuaItem(text: "Second", createdAt: t1, lastMadeAt: t1)
        let c = DuaItem(text: "Never made", createdAt: t1, lastMadeAt: nil)

        let state = AppState(duaItems: [a, b, c])
        #expect(state.featuredDua()?.id == c.id)
        #expect(state.orderedDuasForRotation().map(\.id) == [c.id, b.id, a.id])
    }

    @Test("Recording a dua made moves it to the back of the rotation")
    func recordingMovesDuaToBack() {
        let t1 = Date(timeIntervalSince1970: 1_700_000_000)
        let a = DuaItem(text: "A", createdAt: t1)
        let b = DuaItem(text: "B", createdAt: t1)
        var state = AppState(duaItems: [a, b])

        #expect(state.featuredDua()?.id == a.id)
        state.recordDuaMade(duaID: a.id, at: t1)

        #expect(state.featuredDua()?.id == b.id)
        #expect(state.dua.moments.count == 1)
    }

    @Test("nextDua advances through rotation order and wraps around")
    func nextDuaCycles() {
        let t1 = Date(timeIntervalSince1970: 1_700_000_000)
        let a = DuaItem(text: "A", createdAt: t1)
        let b = DuaItem(text: "B", createdAt: t1)
        let state = AppState(duaItems: [a, b])

        #expect(state.nextDua(after: a.id)?.id == b.id)
        #expect(state.nextDua(after: b.id)?.id == a.id)
    }

    @Test("A personal dua that has never been made mixes into rotation ahead of starters")
    func personalDuaMixesIntoRotation() {
        let t1 = Date(timeIntervalSince1970: 1_700_000_000)
        let personal = DuaItem(text: "Ease for my family", isStarter: false, createdAt: t1)
        let state = AppState(duaItems: [DuaItem(text: "Starter", isStarter: true, createdAt: t1, lastMadeAt: t1), personal])

        #expect(personal.isStarter == false)
        #expect(state.featuredDua()?.id == personal.id)
    }

    @Test("WakeTrigger respects enabled flag and cooldown")
    func wakeTriggerCooldown() {
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)
        let oneHourLater = t0.addingTimeInterval(3600)
        let threeHoursLater = t0.addingTimeInterval(3 * 3600)

        #expect(WakeTrigger.shouldShow(isEnabled: false, lastShownAt: nil, now: t0) == false)
        #expect(WakeTrigger.shouldShow(isEnabled: true, lastShownAt: nil, now: t0) == true)
        #expect(WakeTrigger.shouldShow(isEnabled: true, lastShownAt: t0, now: oneHourLater) == false)
        #expect(WakeTrigger.shouldShow(isEnabled: true, lastShownAt: t0, now: threeHoursLater) == true)
    }

    @Test("Legacy state.json without showPanelOnWake or lastMadeAt still decodes")
    func legacyJSONDecodes() throws {
        let legacy = """
        {
          "dua": { "moments": [] },
          "duaItems": [
            {
              "arabic": "",
              "createdAt": "2026-01-01T00:00:00Z",
              "id": "00000000-0000-0000-0000-000000000001",
              "isStarter": true,
              "source": "",
              "text": "Legacy dua",
              "title": ""
            }
          ],
          "reminders": { "isEnabled": true, "times": [] }
        }
        """
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("sahhalu-legacy-\(UUID().uuidString).json")
        try Data(legacy.utf8).write(to: url)

        let loaded = try JSONStateStore(url: url).load()
        #expect(loaded.showPanelOnWake == false)
        #expect(loaded.duaItems.first?.lastMadeAt == nil)
    }

    @Test("ArabicText.breakAtPause splits the Ibn Hibban dua at its Arabic comma")
    func arabicPauseBreak() {
        let input = "اللَّهُمَّ لَا سَهْلَ إِلَّا مَا جَعَلْتَهُ سَهْلًا، وَأَنْتَ تَجْعَلُ الْحَزْنَ إِذَا شِئْتَ سَهْلًا"
        let broken = ArabicText.breakAtPause(input)
        #expect(broken == "اللَّهُمَّ لَا سَهْلَ إِلَّا مَا جَعَلْتَهُ سَهْلًا،\nوَأَنْتَ تَجْعَلُ الْحَزْنَ إِذَا شِئْتَ سَهْلًا")
    }

    @Test("ArabicText.openingPhrase ends on a whole word or comma pause")
    func arabicOpeningPhrase() {
        let long = "اللَّهُمَّ أَنْتَ رَبِّي، لَا إِلَٰهَ إِلَّا أَنْتَ، خَلَقْتَنِي وَأَنَا عَبْدُكَ، وَأَنَا عَلَى عَهْدِكَ وَوَعْدِكَ مَا اسْتَطَعْتُ"
        let preview = ArabicText.openingPhrase(long)
        #expect(preview == "اللَّهُمَّ أَنْتَ رَبِّي، لَا إِلَٰهَ إِلَّا أَنْتَ…")
    }

    @Test("Every starter has a category and virtue, and upgradeStarters backfills them on existing notebooks")
    func starterCategoryAndVirtueBackfill() {
        for starter in StarterDuas.initial() {
            #expect(starter.category != nil)
            #expect(!starter.virtue.isEmpty)
        }

        let oldStarter = DuaItem(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!,
            title: "Ease in what is difficult",
            text: "O Allah, nothing is easy except what You make easy.",
            isStarter: true,
            createdAt: Date(timeIntervalSince1970: 0)
        )
        var state = AppState(duaItems: [oldStarter], starterVersion: StarterDuas.currentVersion)
        let changed = state.upgradeStarters()

        #expect(changed == true)
        #expect(state.duaItems.first?.category == .ease)
        #expect(state.duaItems.first?.virtue.isEmpty == false)
    }

    @Test("HeaderDateFormatter includes both Gregorian and Hijri dates")
    func headerDateIncludesHijri() {
        let date = Date(timeIntervalSince1970: 1_796_320_000) // Dec 3, 2026
        let formatted = HeaderDateFormatter.format(date)
        #expect(formatted.contains("·"))
        #expect(formatted.contains("December"))
    }
}
