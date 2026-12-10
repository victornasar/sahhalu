import Foundation

/// When or why a dua is typically made.
public enum DuaCategory: String, Codable, CaseIterable, Equatable, Sendable {
    case morning = "Morning"
    case evening = "Evening"
    case morningAndEvening = "Morning & Evening"
    case beforeSleep = "Before sleep"
    case repentance = "Repentance"
    case dhikr = "Dhikr for all times"
    case ease = "Ease & relief"
    case general = "General"

    public var label: String { rawValue }
}

/// Whether a virtue is a specific reward promised in an authentic text, or a sunnah practice.
public enum VirtueKind: String, Codable, Equatable, Sendable {
    case reward
    case sunnah
}

/// A dua in the user's notebook. Writing anything is optional; starter duas are clearly marked.
public struct DuaItem: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    public var title: String
    public var arabic: String
    public var text: String
    public var source: String
    /// Optional short source line for Today (e.g. "Abū Dāwūd 5082 · Ḥasan ṣaḥīḥ"). Full `source` stays in My duas.
    public var displaySource: String?
    /// Optional Qur'an verse numbers aligned with the verses in `arabic`, used to render `﴿n﴾` markers in flowing mode.
    public var verseNumbers: [Int]?
    public var category: DuaCategory?
    public var virtue: String
    public var virtueKind: VirtueKind?
    public var grade: String
    public var note: String
    public var group: String
    /// How many times the dua is traditionally said. 1 when not specified.
    public var repeatCount: Int
    /// The time of day the source suggests for this dua (for example "Night"). Stored only; not used for selection yet.
    public var scheduleMoment: String?
    public var isStarter: Bool
    public var createdAt: Date
    public var lastMadeAt: Date?

    public init(
        id: UUID = UUID(),
        title: String = "",
        arabic: String = "",
        text: String,
        source: String = "",
        displaySource: String? = nil,
        verseNumbers: [Int]? = nil,
        category: DuaCategory? = nil,
        virtue: String = "",
        virtueKind: VirtueKind? = nil,
        grade: String = "",
        note: String = "",
        group: String = "",
        repeatCount: Int = 1,
        scheduleMoment: String? = nil,
        isStarter: Bool = false,
        createdAt: Date,
        lastMadeAt: Date? = nil
    ) {
        self.id = id
        self.title = title
        self.arabic = arabic
        self.text = text
        self.source = source
        self.displaySource = displaySource
        self.verseNumbers = verseNumbers
        self.category = category
        self.virtue = virtue
        self.virtueKind = virtueKind
        self.grade = grade
        self.note = note
        self.group = group
        self.repeatCount = repeatCount
        self.scheduleMoment = scheduleMoment
        self.isStarter = isStarter
        self.createdAt = createdAt
        self.lastMadeAt = lastMadeAt
    }

    /// The highest count Sahhalu taps out one press at a time. Above it, the count is something you say
    /// (on fingers or beads) and one Done finishes the dua.
    public static let tallyLimit = 10

    /// Presses of Done needed to finish this dua: each saying up to `tallyLimit`, otherwise one.
    public var pressesToFinish: Int {
        let count = max(repeatCount, 1)
        return count > Self.tallyLimit ? 1 : count
    }

    /// True when the count is shown as guidance ("Say it 70 times") rather than counted by press.
    public var countIsGuidance: Bool {
        repeatCount > Self.tallyLimit
    }

    /// The note to show under the dua, or empty when it only repeats the virtue line.
    public var displayNote: String {
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedVirtue = virtue.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmedNote == trimmedVirtue ? "" : note
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        title = try container.decodeIfPresent(String.self, forKey: .title) ?? ""
        arabic = try container.decodeIfPresent(String.self, forKey: .arabic) ?? ""
        text = try container.decode(String.self, forKey: .text)
        source = try container.decodeIfPresent(String.self, forKey: .source) ?? ""
        displaySource = try container.decodeIfPresent(String.self, forKey: .displaySource)
        verseNumbers = try container.decodeIfPresent([Int].self, forKey: .verseNumbers)
        category = try container.decodeIfPresent(DuaCategory.self, forKey: .category)
        virtue = try container.decodeIfPresent(String.self, forKey: .virtue) ?? ""
        virtueKind = try container.decodeIfPresent(VirtueKind.self, forKey: .virtueKind)
        grade = try container.decodeIfPresent(String.self, forKey: .grade) ?? ""
        note = try container.decodeIfPresent(String.self, forKey: .note) ?? ""
        group = try container.decodeIfPresent(String.self, forKey: .group) ?? ""
        repeatCount = try container.decodeIfPresent(Int.self, forKey: .repeatCount) ?? 1
        scheduleMoment = try container.decodeIfPresent(String.self, forKey: .scheduleMoment)
        isStarter = try container.decodeIfPresent(Bool.self, forKey: .isStarter) ?? false
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        lastMadeAt = try container.decodeIfPresent(Date.self, forKey: .lastMadeAt)
    }
}

/// Starter duas seeded for the notebook. Each one is marked as a starter so it is easy to edit or delete.
///
/// Every starter cites a source that states the dua's benefit. Wording and grades come from the
/// built-in duas file (sahhalu-duas.json) and must be checked with a trusted person before shipping.
public enum StarterDuas {
    /// Bump when starters are added. Saved notebooks receive only the starters introduced after their version.
    public static let currentVersion = 5

    /// Every starter, in display order.
    public static func initial(createdAt: Date = Date(timeIntervalSince1970: 0)) -> [DuaItem] {
        introduced(after: 0, createdAt: createdAt)
    }

    /// Starters introduced after `version`. A saved notebook that is upgraded gets only these, so starters the user deleted do not come back.
    public static func introduced(after version: Int, createdAt: Date = Date(timeIntervalSince1970: 0)) -> [DuaItem] {
        var items: [DuaItem] = []
        if version < 1 { items += releaseOne(createdAt: createdAt) }
        if version < 2 { items += releaseTwo(createdAt: createdAt) }
        if version < 3 { items += releaseThree(createdAt: createdAt) }
        if version < 5 { items += releaseFour(createdAt: createdAt) }
        return items
    }

    private static func releaseOne(createdAt: Date) -> [DuaItem] {
        [
            DuaItem(
                id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!,
                title: "Ease in what is difficult",
                arabic: "اللَّهُمَّ لَا سَهْلَ إِلَّا مَا جَعَلْتَهُ سَهْلًا، وَأَنْتَ تَجْعَلُ الْحَزْنَ إِذَا شِئْتَ سَهْلًا",
                text: "O Allah, nothing is easy except what You make easy, and You make the difficult easy if You will.",
                source: "Ibn Ḥibbān",
                category: .ease,
                virtue: "Taught by the Prophet ﷺ.",
                virtueKind: .sunnah,
                grade: "Ṣaḥīḥ (Ibn Ḥibbān)",
                isStarter: true,
                createdAt: createdAt
            ),
            DuaItem(
                id: UUID(uuidString: "00000000-0000-0000-0000-000000000002")!,
                title: "Dua of Mūsā",
                arabic: "رَبِّ اشْرَحْ لِي صَدْرِي وَيَسِّرْ لِي أَمْرِي",
                text: "My Lord, expand for me my chest and ease for me my task.",
                source: "Ṭā Hā 20:25–26",
                category: .ease,
                virtue: "The dua of Prophet Mūsā before a great task, preserved in the Qurʾān.",
                virtueKind: .sunnah,
                grade: "Qurʾān",
                isStarter: true,
                createdAt: createdAt
            ),
            DuaItem(
                id: UUID(uuidString: "00000000-0000-0000-0000-000000000003")!,
                title: "Good in both worlds",
                arabic: "رَبَّنَا آتِنَا فِي الدُّنْيَا حَسَنَةً وَفِي الْآخِرَةِ حَسَنَةً وَقِنَا عَذَابَ النَّارِ",
                text: "Our Lord, give us good in this world and good in the Hereafter, and protect us from the punishment of the Fire.",
                source: "Al-Baqarah 2:201",
                category: .general,
                virtue: "The supplication the Prophet ﷺ made most often.",
                virtueKind: .sunnah,
                grade: "Ṣaḥīḥ (al-Bukhārī)",
                isStarter: true,
                createdAt: createdAt
            ),
        ]
    }

    private static func releaseTwo(createdAt: Date) -> [DuaItem] {
        [
            DuaItem(
                id: UUID(uuidString: "00000000-0000-0000-0000-000000000004")!,
                title: "The best way to ask forgiveness",
                arabic: "اللَّهُمَّ أَنْتَ رَبِّي، لَا إِلَٰهَ إِلَّا أَنْتَ، خَلَقْتَنِي وَأَنَا عَبْدُكَ، وَأَنَا عَلَى عَهْدِكَ وَوَعْدِكَ مَا اسْتَطَعْتُ، أَعُوذُ بِكَ مِنْ شَرِّ مَا صَنَعْتُ، أَبُوءُ لَكَ بِنِعْمَتِكَ عَلَيَّ، وَأَبُوءُ لَكَ بِذَنْبِي، فَاغْفِرْ لِي، فَإِنَّهُ لَا يَغْفِرُ الذُّنُوبَ إِلَّا أَنْتَ",
                text: "O Allah, You are my Lord; there is no god but You. You created me and I am Your servant, and I keep Your covenant and promise as best I can. I seek refuge in You from the evil I have done. I acknowledge Your favour upon me and I acknowledge my sin, so forgive me, for none forgives sins but You.",
                source: "Sahih al-Bukhari 6306",
                category: .morningAndEvening,
                virtue: "Said with certainty in the morning and dying before evening, or at night and dying before morning, you will be among the people of Paradise.",
                virtueKind: .reward,
                grade: "Ṣaḥīḥ (al-Bukhārī)",
                isStarter: true,
                createdAt: createdAt
            ),
            DuaItem(
                id: UUID(uuidString: "00000000-0000-0000-0000-000000000005")!,
                title: "A hundred times a day",
                arabic: "سُبْحَانَ اللَّهِ وَبِحَمْدِهِ",
                text: "Glory is to Allah, and praise is to Him.",
                source: "Sahih al-Bukhari 6405",
                category: .morningAndEvening,
                virtue: "Your sins are forgiven, even if they were like the foam of the sea.",
                virtueKind: .reward,
                grade: "Ṣaḥīḥ (al-Bukhārī, Muslim)",
                isStarter: true,
                createdAt: createdAt
            ),
            DuaItem(
                id: UUID(uuidString: "00000000-0000-0000-0000-000000000006")!,
                title: "Turning back in repentance",
                arabic: "أَسْتَغْفِرُ اللَّهَ الَّذِي لَا إِلَٰهَ إِلَّا هُوَ الْحَيُّ الْقَيُّومُ وَأَتُوبُ إِلَيْهِ",
                text: "I ask Allah's forgiveness. There is no god but Him, the Living, the Self-Subsisting, and I turn to Him in repentance.",
                source: "Sunan Abi Dawud 1517",
                category: .repentance,
                virtue: "You are forgiven, even if you had fled from battle.",
                virtueKind: .reward,
                grade: "Ṣaḥīḥ (al-Albānī)",
                isStarter: true,
                createdAt: createdAt
            ),
            DuaItem(
                id: UUID(uuidString: "00000000-0000-0000-0000-000000000007")!,
                title: "A treasure of Paradise",
                arabic: "لَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللَّهِ",
                text: "There is no power and no strength except with Allah.",
                source: "Sahih al-Bukhari 6384",
                category: .dhikr,
                virtue: "A treasure from the treasures of Paradise.",
                virtueKind: .reward,
                grade: "Ṣaḥīḥ (al-Bukhārī, Muslim)",
                isStarter: true,
                createdAt: createdAt
            ),
            DuaItem(
                id: UUID(uuidString: "00000000-0000-0000-0000-000000000008")!,
                title: "The dua of Yūnus",
                arabic: "لَا إِلَٰهَ إِلَّا أَنْتَ سُبْحَانَكَ إِنِّي كُنْتُ مِنَ الظَّالِمِينَ",
                text: "There is no god but You. Glory be to You. I was among the wrongdoers.",
                source: "Al-Anbiyā 21:87 · Jami` at-Tirmidhi 3505",
                category: .ease,
                virtue: "No Muslim calls on Allah with it in any matter without being answered.",
                virtueKind: .reward,
                grade: "Ṣaḥīḥ (al-Albānī)",
                isStarter: true,
                createdAt: createdAt
            ),
        ]
    }
}

/// Moments when dua was made. Stores moments only: no counts, targets, or streaks.
public struct DuaLog: Codable, Equatable, Sendable {
    public static let maxMoments = 500

    public private(set) var moments: [Date]

    public init(moments: [Date] = []) {
        self.moments = Array(moments.suffix(Self.maxMoments))
    }

    public func madeDua(on day: Date, calendar: Calendar) -> Bool {
        moments.contains { calendar.isDate($0, inSameDayAs: day) }
    }

    public mutating func record(at moment: Date) {
        moments.append(moment)
        moments = Array(moments.suffix(Self.maxMoments))
    }

    /// True when the last recorded moment is at least two calendar days before `day`. Never shames: it only enables "Welcome back".
    public func isReturningAfterGap(on day: Date, calendar: Calendar) -> Bool {
        guard let last = moments.last else { return false }
        let days = calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: last),
            to: calendar.startOfDay(for: day)
        ).day ?? 0
        return days >= 2
    }

    /// Removes the latest moment, but only when it was recorded on `day` (for a misjudged tap).
    public mutating func undoLast(on day: Date, calendar: Calendar) {
        guard let last = moments.last, calendar.isDate(last, inSameDayAs: day) else { return }
        moments.removeLast()
    }

    /// Returns the most recent moment recorded on `day`, if any.
    public func lastMoment(on day: Date, calendar: Calendar) -> Date? {
        guard let last = moments.last, calendar.isDate(last, inSameDayAs: day) else { return nil }
        return last
    }
}

/// Pure text formatting helpers for Arabic dua display.
public enum ArabicText {
    /// Breaks a single-line Arabic dua after an Arabic comma (`،`) when one splits the text into roughly even halves.
    public static func breakAtPause(_ text: String) -> String {
        guard !text.contains("\n") else { return text }
        let count = text.count
        guard count > 0 else { return text }

        let target = Double(count) / 2.0
        var bestRange: Range<String.Index>?
        var bestDistance = Double.greatestFiniteMagnitude

        var searchStart = text.startIndex
        while let range = text.range(of: "، ", range: searchStart..<text.endIndex) {
            let pos = Double(text.distance(from: text.startIndex, to: range.lowerBound))
            let ratio = pos / Double(count)
            if ratio >= 0.30 && ratio <= 0.70 {
                let dist = abs(pos - target)
                if dist < bestDistance {
                    bestDistance = dist
                    bestRange = range
                }
            }
            searchStart = range.upperBound
        }

        guard let match = bestRange else { return text }
        var result = text
        result.replaceSubrange(match, with: "،\n")
        return result
    }

    /// Returns a calm opening-phrase preview for list rows, ending on a whole word or natural comma pause.
    public static func openingPhrase(_ text: String, maxWords: Int = 7) -> String {
        let singleLine = text
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !singleLine.isEmpty else { return "" }

        let words = singleLine.split(whereSeparator: \.isWhitespace).map(String.init)
        guard words.count > maxWords else { return singleLine }

        // Prefer ending at an Arabic comma once we have at least 4 words.
        for index in 3..<min(words.count, maxWords) {
            if words[index].hasSuffix("،") {
                let phrase = words[0...index].joined(separator: " ")
                return String(phrase.dropLast()) + "…"
            }
        }

        return words.prefix(maxWords).joined(separator: " ") + "…"
    }

    /// Picks an Arabic font size by length so short duas feel spacious and long ones fit the window.
    public static func fontSize(for text: String) -> Double {
        let count = text.trimmingCharacters(in: .whitespacesAndNewlines).count
        if count <= 75 { return 34 }
        if count <= 160 { return 28 }
        return 25
    }

    /// Converts an integer (e.g. 285) into Arabic-Indic digits (e.g. "٢٨٥") for Qur'an verse markers `﴿٢٨٥﴾`.
    public static func arabicIndic(_ number: Int) -> String {
        let digits: [Character] = ["٠", "١", "٢", "٣", "٤", "٥", "٦", "٧", "٨", "٩"]
        return String(String(number).map { ch in
            if let value = ch.wholeNumberValue, value >= 0, value < 10 {
                return digits[value]
            }
            return ch
        })
    }

    /// Formats a dua's source and grade into one quiet citation line (e.g. "Ṣaḥīḥ al-Bukhārī 6306 · Ṣaḥīḥ").
    public static func citationLine(source: String, grade: String) -> String {
        let trimmedSource = source.trimmingCharacters(in: .whitespacesAndNewlines)
        let shortGrade = shortGradeLabel(grade)
        switch (trimmedSource.isEmpty, shortGrade.isEmpty) {
        case (true, true): return ""
        case (false, true): return trimmedSource
        case (true, false): return shortGrade
        case (false, false):
            if trimmedSource.localizedCaseInsensitiveContains(shortGrade) {
                return trimmedSource
            }
            return "\(trimmedSource) · \(shortGrade)"
        }
    }

    /// Short citation for Today: uses `displaySource` if set, otherwise takes the primary reference before `;` or ` / `.
    public static func shortDisplaySource(displaySource: String?, source: String, grade: String) -> String {
        if let explicit = displaySource?.trimmingCharacters(in: .whitespacesAndNewlines), !explicit.isEmpty {
            return explicit
        }
        let trimmed = source.trimmingCharacters(in: .whitespacesAndNewlines)
        let primary: String
        if let semi = trimmed.firstIndex(of: ";") {
            primary = trimmed[..<semi].trimmingCharacters(in: .whitespacesAndNewlines)
        } else if let slash = trimmed.range(of: " / ") {
            primary = trimmed[..<slash.lowerBound].trimmingCharacters(in: .whitespacesAndNewlines)
        } else {
            primary = trimmed
        }
        return citationLine(source: primary, grade: grade)
    }

    private static func shortGradeLabel(_ grade: String) -> String {
        let trimmed = grade.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        if let paren = trimmed.firstIndex(of: "(") {
            return trimmed[..<paren].trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return trimmed
    }
}

/// Formats the header date with both Gregorian and Umm al-Qura Hijri dates.
public enum HeaderDateFormatter {
    public static func format(_ date: Date, locale: Locale = Locale(identifier: "en_US")) -> String {
        let gregorian = DateFormatter()
        gregorian.locale = locale
        gregorian.calendar = Calendar(identifier: .gregorian)
        gregorian.dateFormat = "EEEE, d MMMM"

        let hijri = DateFormatter()
        hijri.locale = locale
        hijri.calendar = Calendar(identifier: .islamicUmmAlQura)
        hijri.dateFormat = "d MMMM"

        return "\(gregorian.string(from: date)) · \(hijri.string(from: date))"
    }
}
