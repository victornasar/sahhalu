import SwiftUI
import SahhaluCore

/// In-window Settings page styled like a notebook page: plain rows on Paper ground, hairline dividers, Fajr tint.
struct SettingsView: View {
    private enum Section: String, CaseIterable {
        case reminders = "Reminders"
        case moments = "Moments"
        case presence = "Presence"
    }

    @Environment(AppStore.self) private var store

    var onBack: () -> Void

    @State private var activeSection: Section = .reminders
    @State private var locationQuery = ""
    @State private var isLookingUpLocation = false
    @State private var locationError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header: ← Today · Settings
            HStack(alignment: .center, spacing: 14) {
                Button {
                    onBack()
                } label: {
                    HStack(spacing: 4) {
                        Text("←")
                        Text("Today")
                    }
                    .font(.footnote)
                    .foregroundStyle(SahhaluTheme.graphite)
                    .padding(.vertical, 6)
                    .padding(.trailing, 12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.escape, modifiers: [])

                Spacer()

                Text("Settings")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(SahhaluTheme.midad)

                Spacer()

                // Balances ← Today so "Settings" sits optically centered
                Text("← Today")
                    .font(.footnote)
                    .padding(.vertical, 6)
                    .padding(.trailing, 12)
                    .opacity(0)
            }
            .padding(.bottom, 18)

            // Quiet section tabs so every section fits cleanly without scrolling.
            HStack(spacing: 20) {
                ForEach(Section.allCases, id: \.self) { section in
                    let isSelected = activeSection == section
                    Button {
                        withAnimation(SahhaluTheme.settle) {
                            activeSection = section
                        }
                    } label: {
                        VStack(spacing: 6) {
                            Text(section.rawValue)
                                .font(.subheadline.weight(isSelected ? .medium : .regular))
                                .foregroundStyle(isSelected ? SahhaluTheme.midad : SahhaluTheme.graphite)
                            Rectangle()
                                .fill(isSelected ? SahhaluTheme.fajr : Color.clear)
                                .frame(height: 1.5)
                        }
                        .fixedSize()
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
            }
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(SahhaluTheme.hairline)
                    .frame(height: 1)
            }
            .padding(.bottom, 16)

            VStack(alignment: .leading, spacing: 0) {
                switch activeSection {
                case .reminders:
                    remindersSection
                case .moments:
                    momentsSection
                case .presence:
                    presenceSection
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .padding(36)
        .tint(SahhaluTheme.fajr)
    }

    @ViewBuilder
    private var remindersSection: some View {
        row {
            Text("Remind me to make dua")
                .font(.subheadline)
                .foregroundStyle(SahhaluTheme.midad)
            Spacer()
            Toggle("", isOn: Binding(
                get: { store.state.reminders.isEnabled },
                set: { store.setReminderEnabled($0) }
            ))
            .labelsHidden()
            .toggleStyle(.switch)
            .controlSize(.small)
        }

        Group {
            ForEach(Array(store.state.reminders.times.enumerated()), id: \.offset) { index, time in
                row {
                    DatePicker(
                        "Time",
                        selection: Binding(
                            get: { time.date },
                            set: { store.setReminderTime(index: index, to: TimeOfDay($0)) }
                        ),
                        displayedComponents: .hourAndMinute
                    )
                    .labelsHidden()

                    Spacer()

                    Button {
                        store.removeReminderTime(index: index)
                    } label: {
                        Image(systemName: "minus.circle")
                            .font(.footnote)
                            .foregroundStyle(SahhaluTheme.graphite)
                    }
                    .buttonStyle(.plain)
                    .help("Remove this time")
                }
            }

            row {
                Button("+ Add time") {
                    store.addReminderTime()
                }
                .buttonStyle(.plain)
                .font(.footnote.weight(.medium))
                .foregroundStyle(SahhaluTheme.fajr)
                Spacer()
            }
        }
        .opacity(store.state.reminders.isEnabled ? 1 : 0.45)
        .disabled(!store.state.reminders.isEnabled)

        Text("Reminders stop for the day once you've made dua. Snooze pauses for 30 minutes. Missed reminders are never repeated.")
            .font(.caption)
            .foregroundStyle(SahhaluTheme.graphite.opacity(0.8))
            .lineSpacing(3)
            .padding(.top, 10)
    }

    @ViewBuilder
    private var momentsSection: some View {
        row {
            TextField("City or lat, lon (e.g. San Diego)", text: $locationQuery)
                .textFieldStyle(.plain)
                .font(.subheadline)
                .foregroundStyle(SahhaluTheme.midad)
                .onSubmit { resolveManualLocation() }

            if isLookingUpLocation {
                ProgressView()
                    .controlSize(.small)
            } else {
                Button("Set") {
                    resolveManualLocation()
                }
                .buttonStyle(.plain)
                .font(.footnote.weight(.medium))
                .foregroundStyle(SahhaluTheme.fajr)
                .disabled(locationQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                Button("Use my location") {
                    useCurrentLocation()
                }
                .buttonStyle(.plain)
                .font(.footnote)
                .foregroundStyle(SahhaluTheme.graphite)
            }
        }

        if let location = store.state.reminders.location {
            row {
                VStack(alignment: .leading, spacing: 3) {
                    Text(location.label.isEmpty ? String(format: "%.2f, %.2f", location.latitude, location.longitude) : location.label)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(SahhaluTheme.midad)
                    if let schedule = store.todayPrayerSchedule() {
                        Text(prayerSummary(schedule))
                            .font(.caption)
                            .foregroundStyle(SahhaluTheme.graphite)
                    }
                }
                Spacer()
                Button("Clear") {
                    store.setLocation(nil)
                    locationError = nil
                }
                .buttonStyle(.plain)
                .font(.footnote)
                .foregroundStyle(SahhaluTheme.graphite)
            }

            row {
                Text("Calculation method")
                    .font(.subheadline)
                    .foregroundStyle(SahhaluTheme.midad)
                Spacer()
                Picker(
                    "Calculation method",
                    selection: Binding(
                        get: { store.state.reminders.calculationMethod },
                        set: { store.setCalculationMethod($0) }
                    )
                ) {
                    ForEach(PrayerCalculationMethod.allCases, id: \.self) { method in
                        Text(method.label).tag(method)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
            }
        } else {
            row {
                Text("Morning begins")
                    .font(.subheadline)
                    .foregroundStyle(SahhaluTheme.midad)
                Spacer()
                DatePicker(
                    "Morning",
                    selection: Binding(
                        get: { store.state.reminders.morningStart.date },
                        set: { store.setMorningStart(TimeOfDay($0)) }
                    ),
                    displayedComponents: .hourAndMinute
                )
                .labelsHidden()
            }

            row {
                Text("Evening begins")
                    .font(.subheadline)
                    .foregroundStyle(SahhaluTheme.midad)
                Spacer()
                DatePicker(
                    "Evening",
                    selection: Binding(
                        get: { store.state.reminders.eveningStart.date },
                        set: { store.setEveningStart(TimeOfDay($0)) }
                    ),
                    displayedComponents: .hourAndMinute
                )
                .labelsHidden()
            }
        }

        if let locationError {
            Text(locationError)
                .font(.caption)
                .foregroundStyle(SahhaluTheme.graphite)
                .padding(.top, 6)
        }

        row {
            Text("Bedtime")
                .font(.subheadline)
                .foregroundStyle(SahhaluTheme.midad)
            Spacer()
            DatePicker(
                "Bedtime",
                selection: Binding(
                    get: { store.state.reminders.bedtime.date },
                    set: { store.setBedtime(TimeOfDay($0)) }
                ),
                displayedComponents: .hourAndMinute
            )
            .labelsHidden()
        }

        Text("Set a city or coordinates to follow local salat times (Fajr, Dhuhr, Asr, Isha), or leave blank for manual times. Bedtime switches Today to Before sleep.")
            .font(.caption)
            .foregroundStyle(SahhaluTheme.graphite.opacity(0.8))
            .lineSpacing(3)
            .padding(.top, 10)
    }

    @ViewBuilder
    private var presenceSection: some View {
        row {
            Text("Theme")
                .font(.subheadline)
                .foregroundStyle(SahhaluTheme.midad)
            Spacer()
            Picker("", selection: Binding(
                get: { store.state.appearance },
                set: { store.setAppearance($0) }
            )) {
                ForEach(AppAppearance.allCases, id: \.self) { option in
                    Text(option.label).tag(option)
                }
            }
            .labelsHidden()
            .pickerStyle(.segmented)
            .frame(width: 196)
        }

        row {
            Text("Show dua panel when Mac wakes or unlocks")
                .font(.subheadline)
                .foregroundStyle(SahhaluTheme.midad)
            Spacer()
            Toggle("", isOn: Binding(
                get: { store.state.showPanelOnWake },
                set: { store.setShowPanelOnWake($0) }
            ))
            .labelsHidden()
            .toggleStyle(.switch)
            .controlSize(.small)
        }

        row {
            Text("Launch Sahhalu at login")
                .font(.subheadline)
                .foregroundStyle(SahhaluTheme.midad)
            Spacer()
            Toggle("", isOn: Binding(
                get: { store.launchAtLogin },
                set: { store.setLaunchAtLogin($0) }
            ))
            .labelsHidden()
            .toggleStyle(.switch)
            .controlSize(.small)
        }

        row {
            Text("Quick panel shortcut")
                .font(.subheadline)
                .foregroundStyle(SahhaluTheme.midad)
            Spacer()
            HStack(spacing: 4) {
                keycap("Shift")
                keycap("⌥")
                keycap("Space")
            }
        }

        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Text("Press")
                keycap("Shift", compact: true)
                keycap("⌥", compact: true)
                keycap("Space", compact: true)
                Text("anywhere to open the dua panel.")
            }
            Text("Wake prompts appear at most once every 3 hours and dismiss on their own.")
        }
        .font(.caption)
        .foregroundStyle(SahhaluTheme.graphite.opacity(0.8))
        .padding(.top, 10)
    }

    private func keycap(_ label: String, compact: Bool = false) -> some View {
        Text(label)
            .font(.system(size: compact ? 10 : 11, weight: .medium, design: .rounded))
            .foregroundStyle(SahhaluTheme.graphite)
            .padding(.horizontal, compact ? 5 : 6)
            .padding(.vertical, compact ? 2 : 3)
            .background(
                SahhaluTheme.paperElevated,
                in: RoundedRectangle(cornerRadius: compact ? 4 : 5, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: compact ? 4 : 5, style: .continuous)
                    .strokeBorder(SahhaluTheme.hairline, lineWidth: 1)
            )
    }

    private func row<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: 12) {
                content()
            }
            .padding(.vertical, 9)

            Rectangle()
                .fill(SahhaluTheme.hairline)
                .frame(height: 1)
        }
    }

    private func resolveManualLocation() {
        let query = locationQuery
        isLookingUpLocation = true
        locationError = nil
        Task { @MainActor in
            defer { isLookingUpLocation = false }
            do {
                let resolved = try await LocationProvider.shared.resolve(query: query)
                store.setLocation(resolved)
                locationQuery = ""
            } catch {
                locationError = error.localizedDescription
            }
        }
    }

    private func useCurrentLocation() {
        isLookingUpLocation = true
        locationError = nil
        Task { @MainActor in
            defer { isLookingUpLocation = false }
            do {
                let resolved = try await LocationProvider.shared.requestCurrentLocation()
                store.setLocation(resolved)
                locationQuery = ""
            } catch {
                locationError = error.localizedDescription
            }
        }
    }

    private func prayerSummary(_ schedule: PrayerSchedule) -> String {
        func fmt(_ t: TimeOfDay) -> String {
            t.date.formatted(date: .omitted, time: .shortened)
        }
        return "Fajr \(fmt(schedule.fajr)) · Dhuhr \(fmt(schedule.dhuhr)) · Asr \(fmt(schedule.asr)) · Maghrib \(fmt(schedule.maghrib)) · Isha \(fmt(schedule.isha))"
    }
}
