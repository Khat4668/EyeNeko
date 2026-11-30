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
    @AppStorage(PrefKey.soundEnabled) private var soundEnabled = true

    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginNeedsApproval = SMAppService.mainApp.status == .requiresApproval

    /// Понедельник первым
    private let weekdayOrder = [2, 3, 4, 5, 6, 7, 1]

    var body: some View {
        Form {
            Section("Короткие перерывы") {
                Toggle("Включены", isOn: $shortEnabled)
                Stepper("Каждые \(shortIntervalMinutes) мин", value: $shortIntervalMinutes, in: 1...60)
                Stepper("Длительность \(shortDurationSeconds) сек", value: $shortDurationSeconds, in: 5...120, step: 5)
                Stepper("Откладывать на \(shortPostponeMinutes) мин", value: $shortPostponeMinutes, in: 1...10)
                Button("Проверить короткий перерыв") {
                    BreakScheduler.shared.startNow(.short)
                }
            }

            Section("Длинные перерывы") {
                Toggle("Включены", isOn: $longEnabled)
                Stepper("Каждые \(longIntervalMinutes) мин", value: $longIntervalMinutes, in: 10...240, step: 5)
                Stepper("Длительность \(longDurationMinutes) мин", value: $longDurationMinutes, in: 1...30)
                Toggle("Предупреждать заранее", isOn: $warningEnabled)
                Stepper("За \(warningSeconds) сек", value: $warningSeconds, in: 10...300, step: 10)
                    .disabled(!warningEnabled)
                Stepper("Откладывать на \(postponeMinutes) мин", value: $postponeMinutes, in: 1...30)
                Button("Проверить длинный перерыв") {
                    BreakScheduler.shared.startNow(.long)
                }
            }

            Section {
                Toggle("Строгий режим", isOn: $strictMode)
            } footer: {
                Text("Перерыв нельзя пропустить или отложить.")
            }

            Section {
                Toggle("Не начинать перерыв во время созвона", isOn: $pauseDuringCalls)
            } footer: {
                Text("Пока какое-то приложение использует микрофон, перерыв ждет и начнется после звонка.")
            }

            Section {
                Stepper("Считать перерывом через \(idleResetMinutes) мин", value: $idleResetMinutes, in: 5...60)
                Toggle("Видео и созвоны - не перерыв", isOn: $respectVideo)
            } header: {
                Text("Когда ты не за компом")
            } footer: {
                Text("Если столько времени не трогать мышь и клавиатуру, таймеры начнутся заново.")
            }

            Section("Расписание") {
                ForEach(weekdayOrder, id: \.self) { weekday in
                    DayScheduleRow(weekday: weekday)
                }
            }

            Section {
                Toggle("Звук в конце перерыва", isOn: $soundEnabled)
                Toggle("Запускать при входе в систему", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, newValue in
                        LoginItem.setEnabled(newValue)
                        refreshLoginStatus()
                    }
            } header: {
                Text("Прочее")
            } footer: {
                if loginNeedsApproval {
                    Text("Разреши EyeNeko в Системных настройках: Основные - Объекты входа.")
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
                Text("Конец раньше начала - в этот день перерывов не будет")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        }
    }

    private var row: some View {
        HStack {
            Toggle(Self.dayName(weekday), isOn: $enabled)
            Spacer()
            Picker("С", selection: $startHour) {
                ForEach(0..<24, id: \.self) { hour in
                    Text("\(hour):00").tag(hour)
                }
            }
            .labelsHidden()
            .frame(width: 80)
            .disabled(!enabled)
            Text("-")
            Picker("До", selection: $endHour) {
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
        let names = ["Воскресенье", "Понедельник", "Вторник", "Среда", "Четверг", "Пятница", "Суббота"]
        return names[weekday - 1]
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
            print("Не получилось изменить автозапуск: \(error)")
        }
    }
}

#Preview {
    SettingsView()
}
