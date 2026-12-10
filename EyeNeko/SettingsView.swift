import Foundation
import SwiftUI
import ServiceManagement

struct SettingsView: View {
    @AppStorage(PrefKey.shortEnabled) private var shortEnabled = true
    @AppStorage(PrefKey.shortIntervalMinutes) private var shortIntervalMinutes = 10
    @AppStorage(PrefKey.shortDurationSeconds) private var shortDurationSeconds = 10
    @AppStorage(PrefKey.shortPostponeMinutes) private var shortPostponeMinutes = 2

    @AppStorage(PrefKey.longEnabled) private var longEnabled = true
    @AppStorage(PrefKey.longIntervalMinutes) private var longIntervalMinutes = 60
    @AppStorage(PrefKey.longDurationMinutes) private var longDurationMinutes = 5

    @AppStorage(PrefKey.warningEnabled) private var warningEnabled = true
    @AppStorage(PrefKey.warningSeconds) private var warningSeconds = 60
    @AppStorage(PrefKey.postponeMinutes) private var postponeMinutes = 5

    @AppStorage(PrefKey.strictMode) private var strictMode = false
    @AppStorage(PrefKey.idleResetMinutes) private var idleResetMinutes = 15
    @AppStorage(PrefKey.respectVideo) private var respectVideo = true
    @AppStorage(PrefKey.pauseDuringCalls) private var pauseDuringCalls = true
    @AppStorage(PrefKey.pauseDuringVideo) private var pauseDuringVideo = true
    @AppStorage(PrefKey.soundEnabled) private var soundEnabled = true

    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginNeedsApproval = SMAppService.mainApp.status == .requiresApproval

    /// Понедельник первым
    private let weekdayOrder = [2, 3, 4, 5, 6, 7, 1]

    var body: some View {
        Form {
            Section("Short breaks") {
                Toggle("Enabled", isOn: $shortEnabled)
                Stepper("Every \(shortIntervalMinutes) min", value: $shortIntervalMinutes, in: 1...60)
                Stepper("Duration \(shortDurationSeconds) sec", value: $shortDurationSeconds, in: 5...120, step: 5)
                Stepper("Postpone for \(shortPostponeMinutes) min", value: $shortPostponeMinutes, in: 1...10)
                Button("Test short break") {
                    BreakScheduler.shared.startNow(.short)
                }
            }

            Section("Long breaks") {
                Toggle("Enabled", isOn: $longEnabled)
                Stepper("Every \(longIntervalMinutes) min", value: $longIntervalMinutes, in: 10...240, step: 5)
                Stepper("Duration \(longDurationMinutes) min", value: $longDurationMinutes, in: 1...30)
                Toggle("Warn in advance", isOn: $warningEnabled)
                Stepper("\(warningSeconds) sec before", value: $warningSeconds, in: 10...300, step: 10)
                    .disabled(!warningEnabled)
                Stepper("Postpone for \(postponeMinutes) min", value: $postponeMinutes, in: 1...30)
                Button("Test long break") {
                    BreakScheduler.shared.startNow(.long)
                }
            }

            Section {
                Toggle("Strict mode", isOn: $strictMode)
            } footer: {
                Text("Breaks can't be skipped or postponed.")
            }

            Section {
                Toggle("Don't start a break during a call", isOn: $pauseDuringCalls)
                Toggle("Don't start a break during a video", isOn: $pauseDuringVideo)
            } footer: {
                Text("The break waits while an app is using the microphone or a video is playing, and starts a minute after it ends.")
            }

            Section {
                Stepper("Count as a break after \(idleResetMinutes) min", value: $idleResetMinutes, in: 5...60)
                Toggle("Videos and calls don't count as away", isOn: $respectVideo)
            } header: {
                Text("When you're away")
            } footer: {
                Text("If you don't touch the mouse or keyboard for this long, the timers start over.")
            }

            Section("Schedule") {
                ForEach(weekdayOrder, id: \.self) { weekday in
                    DayScheduleRow(weekday: weekday)
                }
            }

            Section {
                Toggle("Sound at the end of a break", isOn: $soundEnabled)
                Toggle("Open at login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, newValue in
                        LoginItem.setEnabled(newValue)
                        refreshLoginStatus()
                    }
            } header: {
                Text("Other")
            } footer: {
                if loginNeedsApproval {
                    Text("Allow EyeNeko in System Settings: General - Login Items.")
                        .foregroundStyle(.orange)
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 460, height: 640)
        .onAppear {
            refreshLoginStatus()
        }
    }

    /// Показываем реальное состояние автозапуска, а не то, что нажали: система может не разрешить
    private func refreshLoginStatus() {
        let status = SMAppService.mainApp.status
        let isOn = status == .enabled || status == .requiresApproval
        if launchAtLogin != isOn {
            launchAtLogin = isOn
        }
        loginNeedsApproval = status == .requiresApproval
    }
}

/// Строка расписания для одного дня: включен ли день и с какого по какой час
struct DayScheduleRow: View {
    let weekday: Int

    @AppStorage private var enabled: Bool
    @AppStorage private var startHour: Int
    @AppStorage private var endHour: Int

    init(weekday: Int) {
        self.weekday = weekday
        _enabled = AppStorage(wrappedValue: Prefs.isWorkday(weekday), PrefKey.dayEnabled(weekday))
        _startHour = AppStorage(wrappedValue: 0, PrefKey.dayStart(weekday))
        _endHour = AppStorage(wrappedValue: 24, PrefKey.dayEnd(weekday))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            row
            if enabled && endHour <= startHour {
                Text("End is before start - no breaks on this day")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        }
    }

    private var row: some View {
        HStack {
            Toggle(Self.dayName(weekday), isOn: $enabled)
            Spacer()
            Picker("From", selection: $startHour) {
                ForEach(0..<24, id: \.self) { hour in
                    Text("\(hour):00").tag(hour)
                }
            }
            .labelsHidden()
            .frame(width: 80)
            .disabled(!enabled)
            Text("-")
            Picker("To", selection: $endHour) {
                ForEach(1...24, id: \.self) { hour in
                    Text("\(hour):00").tag(hour)
                }
            }
            .labelsHidden()
            .frame(width: 80)
            .disabled(!enabled)
        }
    }

    static func dayName(_ weekday: Int) -> String {
        // Названия дней берем у системы - они сами переводятся на язык macOS
        let name = Calendar.current.standaloneWeekdaySymbols[weekday - 1]
        return name.prefix(1).uppercased() + name.dropFirst()
    }
}

enum LoginItem {
    static func setEnabled(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            print("Could not change launch at login: \(error)")
        }
    }
}

#Preview {
    SettingsView()
}
