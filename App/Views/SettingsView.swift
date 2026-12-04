import SwiftUI
import SahhaluCore

/// In-window Settings page styled like a notebook page: plain rows on Paper ground, hairline dividers, Fajr tint.
struct SettingsView: View {
    @Environment(AppStore.self) private var store

    var onBack: () -> Void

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
                    .opacity(0)
            }
            .padding(.bottom, 20)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    // 1. Reminders
                    sectionHeader("Reminders")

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
                        .padding(.top, 8)
                        .padding(.bottom, 22)

                    // 2. Moments
                    sectionHeader("Moments")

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

                    Text("Bedtime switches Today to the Before sleep duas, including when you're working late.")
                        .font(.caption)
                        .foregroundStyle(SahhaluTheme.graphite.opacity(0.8))
                        .lineSpacing(3)
                        .padding(.top, 8)
                        .padding(.bottom, 22)

                    // 3. Presence
                    sectionHeader("Presence")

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
                        Text("⌃⌥Space")
                            .font(.footnote.monospaced())
                            .foregroundStyle(SahhaluTheme.graphite)
                    }

                    Text("Press ⌃⌥Space anywhere to open the dua panel. Wake prompts appear at most once every 3 hours and dismiss on their own.")
                        .font(.caption)
                        .foregroundStyle(SahhaluTheme.graphite.opacity(0.8))
                        .lineSpacing(3)
                        .padding(.top, 8)
                        .padding(.bottom, 28)
                }
            }
            .frame(maxHeight: .infinity)
            .mask(
                VStack(spacing: 0) {
                    Color.black
                    LinearGradient(
                        colors: [.black, .clear],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: 24)
                }
            )
        }
        .padding(36)
        .tint(SahhaluTheme.fajr)
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.caption.weight(.medium))
            .foregroundStyle(SahhaluTheme.graphite.opacity(0.8))
            .padding(.bottom, 6)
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
}
