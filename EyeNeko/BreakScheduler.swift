import Foundation
import Observation

enum BreakKind {
    case short
    case long
}

enum SchedulerStatus {
    case working
    case paused
    case offSchedule
    case away
    case inCall
    case onBreak
}

/// Сердце приложения: раз в секунду считает рабочее время и решает, когда пора на перерыв.
@Observable
final class BreakScheduler {
    static let shared = BreakScheduler()

    private(set) var status: SchedulerStatus = .working
    private(set) var workedSinceShort: TimeInterval = 0
    private(set) var workedSinceLong: TimeInterval = 0
    private(set) var pausedUntil: Date?
    private(set) var pausedForever = false

    let presenter = BreakPresenter()

    @ObservationIgnored private var lastTick = Date()
    @ObservationIgnored private var warningShown = false
    @ObservationIgnored private var tickTask: Task<Void, Never>?

    /// Сколько секунд без действий считается "отошел" - таймеры встают на паузу
    private let idlePauseThreshold: TimeInterval = 120

    private init() {}

    var isPaused: Bool {
        return pausedForever || pausedUntil != nil
    }

    var secondsUntilLong: TimeInterval {
        return max(0, Prefs.longInterval - workedSinceLong)
    }

    var secondsUntilShort: TimeInterval {
        return max(0, Prefs.shortInterval - workedSinceShort)
    }

    func start() {
        guard tickTask == nil else {
            return
        }
        presenter.onBreakFinished = { [weak self] kind in
            self?.breakFinished(kind)
        }
        presenter.onBreakPostponed = { [weak self] kind in
            self?.breakPostponed(kind)
        }
        lastTick = Date()
        tickTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                self?.tick()
            }
        }
    }

    // MARK: - Действия из меню и окон

    func startNow(_ kind: BreakKind) {
        if presenter.isShowingBreak {
            return
        }
        startBreak(kind)
    }

    func postponeLongBreak() {
        workedSinceLong = max(0, Prefs.longInterval - TimeInterval(Prefs.postponeMinutes * 60))
        warningShown = false
        presenter.hideWarning()
    }

    func pause(for seconds: TimeInterval) {
        pausedForever = false
        pausedUntil = Date().addingTimeInterval(seconds)
        applyPause()
    }

    func pauseUntilTomorrow() {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        pausedForever = false
        pausedUntil = calendar.date(byAdding: .day, value: 1, to: today)
        applyPause()
    }

    func pauseIndefinitely() {
        pausedUntil = nil
        pausedForever = true
        applyPause()
    }

    func resume() {
        pausedUntil = nil
        pausedForever = false
        lastTick = Date()
        status = .working
    }

    // MARK: - Логика

    private func applyPause() {
        status = .paused
        warningShown = false
        presenter.hideWarning()
    }

    private func tick() {
        let now = Date()
        let delta = now.timeIntervalSince(lastTick)
        lastTick = now

        if presenter.isShowingBreak {
            status = .onBreak
            return
        }

        // Между тиками прошло много времени - Мак спал. Если долго, это и есть перерыв
        if delta > 30 && delta >= Prefs.idleReset {
            resetCounters()
        }

        if let until = pausedUntil, now >= until {
            resume()
        }
        if isPaused {
            status = .paused
            return
        }

        if !Prefs.isWithinSchedule(now) {
            // Вне расписания счетчики обнуляются, чтобы утром день начался с чистого листа
            status = .offSchedule
            resetCounters()
            return
        }

        var idle = IdleMonitor.secondsSinceLastInput()
        if idle >= idlePauseThreshold && Prefs.respectVideo && IdleMonitor.isSomeoneKeepingDisplayAwake() {
            // Мышь не трогали, но идет видео или созвон - человек смотрит в экран
            idle = 0
        }

        if idle >= Prefs.idleReset {
            resetCounters()
            status = .away
            return
        }
        if idle >= idlePauseThreshold {
            status = .away
            return
        }

        status = .working
        // Ограничиваем шаг, чтобы сон или зависание не засчитались как работа
        let step = min(delta, 5)
        workedSinceShort += step
        workedSinceLong += step
        checkBreaks()
    }

    private func checkBreaks() {
        let longDue = Prefs.longEnabled && workedSinceLong >= Prefs.longInterval
        let shortDue = Prefs.shortEnabled && workedSinceShort >= Prefs.shortInterval
        let warningDue = Prefs.longEnabled && Prefs.warningEnabled && !warningShown
            && Prefs.longInterval - workedSinceLong <= Prefs.warningLead

        // Во время созвона перерыв ждет. Начнется сразу, как микрофон освободится
        if (longDue || shortDue || warningDue) && Prefs.pauseDuringCalls && CallMonitor.isMicrophoneInUse() {
            status = .inCall
            presenter.hideWarning()
            return
        }

        if Prefs.longEnabled {
            let untilLong = Prefs.longInterval - workedSinceLong
            if untilLong <= 0 {
                startBreak(.long)
                return
            }
            if Prefs.warningEnabled && !warningShown && untilLong <= Prefs.warningLead {
                warningShown = true
                presenter.showWarning(canPostpone: !Prefs.strictMode)
            }
        }

        if Prefs.shortEnabled && workedSinceShort >= Prefs.shortInterval {
            // Длинный перерыв вот-вот, короткий уже не нужен
            if Prefs.longEnabled && Prefs.longInterval - workedSinceLong < 60 {
                workedSinceShort = 0
                return
            }
            startBreak(.short)
        }
    }

    private func startBreak(_ kind: BreakKind) {
        warningShown = false
        presenter.hideWarning()
        status = .onBreak
        presenter.show(kind)
    }

    private func breakFinished(_ kind: BreakKind) {
        // Даже если перерыв пропустили, счетчик сбрасываем, иначе он начнется снова через секунду
        if kind == .long {
            resetCounters()
        } else {
            workedSinceShort = 0
        }
        lastTick = Date()
        status = .working
    }

    private func breakPostponed(_ kind: BreakKind) {
        if kind == .long {
            workedSinceLong = max(0, Prefs.longInterval - TimeInterval(Prefs.postponeMinutes * 60))
            warningShown = false
        } else {
            workedSinceShort = max(0, Prefs.shortInterval - TimeInterval(Prefs.shortPostponeMinutes * 60))
        }
        lastTick = Date()
        status = .working
    }

    private func resetCounters() {
        workedSinceShort = 0
        workedSinceLong = 0
        warningShown = false
        presenter.hideWarning()
    }

    // MARK: - Текст для меню

    var statusText: String {
        switch status {
        case .paused:
            if let until = pausedUntil {
                if Calendar.current.isDateInToday(until) {
                    let time = until.formatted(date: .omitted, time: .shortened)
                    return String(localized: "Paused until \(time)")
                }
                return String(localized: "Paused until tomorrow")
            }
            return String(localized: "Paused until you turn it back on")
        case .offSchedule:
            return String(localized: "Outside your schedule")
        case .away:
            return String(localized: "You're away, timer paused")
        case .inCall:
            return String(localized: "On a call, the break will wait")
        case .onBreak:
            return String(localized: "On a break")
        case .working:
            var parts: [String] = []
            if Prefs.shortEnabled {
                let minutes = Self.roundedMinutes(secondsUntilShort)
                parts.append(String(localized: "short in \(minutes) min"))
            }
            if Prefs.longEnabled {
                let minutes = Self.roundedMinutes(secondsUntilLong)
                parts.append(String(localized: "long in \(minutes) min"))
            }
            if parts.isEmpty {
                return String(localized: "Breaks are off")
            }
            let list = parts.joined(separator: ", ")
            return String(localized: "Next break: \(list)")
        }
    }

    private static func roundedMinutes(_ seconds: TimeInterval) -> Int {
        return max(1, Int((seconds / 60).rounded(.up)))
    }
}
