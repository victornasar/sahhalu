import Foundation
import Testing
@testable import SahhaluCore

@Suite("StarterDuas")
struct StarterDuasTests {
    @Test("The first starter stays the Ibn Ḥibbān dua the app is named after")
    func firstStarterIsUnchanged() {
        let first = StarterDuas.initial().first
        #expect(first?.source == "Ibn Ḥibbān")
        #expect(first?.isStarter == true)
    }

    @Test("Every starter is marked, cited, and has a unique id")
    func startersAreWellFormed() {
        let starters = StarterDuas.initial()
        #expect(starters.count == 54)
        #expect(Set(starters.map(\.id)).count == starters.count)
        for dua in starters {
            #expect(dua.isStarter, "\(dua.title) must be marked as a starter")
            #expect(!dua.source.isEmpty, "\(dua.title) must cite a source")
            if dua.grade == "Personal" {
                #expect(!dua.text.isEmpty, "\(dua.title) needs text")
            } else {
                #expect(!dua.arabic.isEmpty && !dua.text.isEmpty, "\(dua.title) needs Arabic and a translation")
            }
        }
    }

    @Test("Every starter says whether its virtue is a reward or a sunnah, and gives a grade")
    func startersCarryVirtueKindAndGrade() {
        for dua in StarterDuas.initial() {
            #expect(dua.virtueKind != nil, "\(dua.title) needs a virtueKind")
            #expect(!dua.grade.isEmpty, "\(dua.title) needs a grade")
        }
    }

    @Test("Starter ids are stable across calls, so upgrades match existing notebooks")
    func startersHaveStableIDs() {
        let first = StarterDuas.initial(createdAt: Date(timeIntervalSince1970: 1)).map(\.id)
        let second = StarterDuas.initial(createdAt: .now).map(\.id)
        #expect(first == second)
    }

    @Test("A notebook saved before versioning gets only the new starters, once")
    func upgradeAddsNewStartersOnce() {
        var state = AppState(duaItems: Array(StarterDuas.initial().prefix(3)), starterVersion: nil)
        #expect(state.duaItems.count == 3)

        let firstChange = state.upgradeStarters(createdAt: .now)
        #expect(firstChange)
        #expect(state.duaItems.count == StarterDuas.initial().count)
        #expect(state.starterVersion == StarterDuas.currentVersion)

        let secondChange = state.upgradeStarters(createdAt: .now)
        #expect(!secondChange)
        #expect(state.duaItems.count == StarterDuas.initial().count)
    }

    @Test("A starter the user deleted is not restored by an upgrade")
    func upgradeRespectsDeletion() {
        var items = Array(StarterDuas.initial().prefix(3))
        let deletedID = items[1].id
        items.removeAll { $0.id == deletedID }
        var state = AppState(duaItems: items, starterVersion: nil)

        state.upgradeStarters(createdAt: .now)

        #expect(!state.duaItems.contains { $0.id == deletedID })
        #expect(state.duaItems.count == StarterDuas.initial().count - 1)
    }

    @Test("User-written duas are kept through an upgrade")
    func upgradeKeepsUserDuas() {
        var state = AppState(
            duaItems: [DuaItem(title: "Mine", text: "My own words.", createdAt: .now)],
            starterVersion: nil
        )
        state.upgradeStarters(createdAt: .now)
        #expect(state.duaItems.first?.title == "Mine")
        #expect(state.duaItems.first?.isStarter == false)
    }
}
