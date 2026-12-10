import Foundation

/// Ключи настроек в UserDefaults. Используются и в SettingsView (@AppStorage), и в логике таймеров.
enum PrefKey {
    static let shortEnabled = "shortEnabled"
    static let shortIntervalMinutes = "shortIntervalMinutes"
    static let shortDurationSeconds = "shortDurationSeconds"
    static let shortPostponeMinutes = "shortPostponeMinutes"

    static let longEnabled = "longEnabled"
    static let longIntervalMinutes = "longIntervalMinutes"
    static let longDurationMinutes = "longDurationMinutes"

    static let warningEnabled = "warningEnabled"
    static let warningSeconds = "warningSeconds"
    static let postponeMinutes = "postponeMinutes"

    static let strictMode = "strictMode"
    static let idleResetMinutes = "idleResetMinutes"
    static let respectVideo = "respectVideo"
    static let pauseDuringCalls = "pauseDuringCalls"
    static let pauseDuringVideo = "pauseDuringVideo"
    static let soundEnabled = "soundEnabled"

    // Расписание: weekday как в Calendar - 1 воскресенье, 2 понедельник ... 7 суббота
    static func dayEnabled(_ weekday: Int) -> String { "day\(weekday)Enabled" }
    static func dayStart(_ weekday: Int) -> String { "day\(weekday)Start" }
    static func dayEnd(_ weekday: Int) -> String { "day\(weekday)End" }
}

/// Чтение настроек. Значения по умолчанию - как в EyeLeo.
enum Prefs {
    static let defaults = UserDefaults.standard

    static func registerDefaults() {
        var values: [String: Any] = [
            PrefKey.shortEnabled: true,
            PrefKey.shortIntervalMinutes: 10,
            PrefKey.shortDurationSeconds: 10,
            PrefKey.shortPostponeMinutes: 2,
            PrefKey.longEnabled: true,
            PrefKey.longIntervalMinutes: 60,
            PrefKey.longDurationMinutes: 5,
            PrefKey.warningEnabled: true,
            PrefKey.warningSeconds: 60,
            PrefKey.postponeMinutes: 5,
            PrefKey.strictMode: false,
            PrefKey.idleResetMinutes: 15,
            PrefKey.respectVideo: true,
            PrefKey.pauseDuringCalls: true,
            PrefKey.pauseDuringVideo: true,
            PrefKey.soundEnabled: true,
        ]
        for weekday in 1...7 {
            values[PrefKey.dayEnabled(weekday)] = isWorkday(weekday)
            values[PrefKey.dayStart(weekday)] = 0
            values[PrefKey.dayEnd(weekday)] = 24
        }
        defaults.register(defaults: values)
    }

    static func isWorkday(_ weekday: Int) -> Bool {
        return weekday >= 2 && weekday <= 6
    }

    static var shortEnabled: Bool { defaults.bool(forKey: PrefKey.shortEnabled) }
    static var shortInterval: TimeInterval { minutes(PrefKey.shortIntervalMinutes) }
    static var shortDuration: TimeInterval { TimeInterval(max(1, defaults.integer(forKey: PrefKey.shortDurationSeconds))) }

    static var shortPostponeMinutes: Int { max(1, defaults.integer(forKey: PrefKey.shortPostponeMinutes)) }

    static var longEnabled: Bool { defaults.bool(forKey: PrefKey.longEnabled) }
    static var longInterval: TimeInterval { minutes(PrefKey.longIntervalMinutes) }
    static var longDuration: TimeInterval { minutes(PrefKey.longDurationMinutes) }

    static var warningEnabled: Bool { defaults.bool(forKey: PrefKey.warningEnabled) }
    static var warningLead: TimeInterval { TimeInterval(max(1, defaults.integer(forKey: PrefKey.warningSeconds))) }
    static var postponeMinutes: Int { max(1, defaults.integer(forKey: PrefKey.postponeMinutes)) }

    static var strictMode: Bool { defaults.bool(forKey: PrefKey.strictMode) }
    static var idleReset: TimeInterval { minutes(PrefKey.idleResetMinutes) }
    static var respectVideo: Bool { defaults.bool(forKey: PrefKey.respectVideo) }
    static var pauseDuringCalls: Bool { defaults.bool(forKey: PrefKey.pauseDuringCalls) }
    static var pauseDuringVideo: Bool { defaults.bool(forKey: PrefKey.pauseDuringVideo) }
    static var soundEnabled: Bool { defaults.bool(forKey: PrefKey.soundEnabled) }

    /// Работает ли приложение в этот момент по расписанию
    static func isWithinSchedule(_ date: Date) -> Bool {
        let calendar = Calendar.current
        let weekday = calendar.component(.weekday, from: date)
        if !defaults.bool(forKey: PrefKey.dayEnabled(weekday)) {
            return false
        }
        let hour = calendar.component(.hour, from: date)
        let start = defaults.integer(forKey: PrefKey.dayStart(weekday))
        let end = defaults.integer(forKey: PrefKey.dayEnd(weekday))
        return hour >= start && hour < end
    }

    private static func minutes(_ key: String) -> TimeInterval {
        return TimeInterval(max(1, defaults.integer(forKey: key)) * 60)
    }
}
