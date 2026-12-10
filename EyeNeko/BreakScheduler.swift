import Foundation
import AppKit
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
    case watchingVideo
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

    /// Строка статуса для меню. Отдельное хранимое свойство, а не вычисляемое:
    /// меню смотрит только на нее, и SwiftUI пересобирает меню, лишь когда текст реально поменялся.
    /// Иначе меню перестраивалось каждую секунду и подменю "Пауза" мигало.
    private(set) var statusText = ""

    /// Перерыв, который ждал конца созвона или видео: после них даем минуту и показываем напоминание
    private(set) var afterCallKind: BreakKind?
    private(set) var afterCallCountdown: TimeInterval = 0

    let presenter = BreakPresenter()

    @ObservationIgnored private var lastTick = Date()
    @ObservationIgnored private var warningShown = false
    @ObservationIgnored private var tickTask: Task<Void, Never>?
    @ObservationIgnored private var isMenuOpen = false
    @ObservationIgnored private var menuObservers: [NSObjectProtocol] = []
    @ObservationIgnored private var sleepObservers: [NSObjectProtocol] = []
    @ObservationIgnored private var sleepStartedAt: Date?
    @ObservationIgnored private var breakWaited = false

    /// Сколько секунд без действий считается "отошел" - таймеры встают на паузу
    private let idlePauseThreshold: TimeInterval = 120

    /// Сколько ждем после созвона или видео, прежде чем показать перерыв
    private let afterCallGrace: TimeInterval = 60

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

    /// Сколько секунд показывать в напоминании в углу
    var warningSeconds: TimeInterval {
        if afterCallKind != nil {
            return max(0, afterCallCountdown)
        }
        return secondsUntilLong
    }

    /// До длинного перерыва меньше, чем его отсрочка - короткий уже ни к чему.
    /// Так после "Отложить длинный" короткий не влезает между ними.
    private var isLongSoon: Bool {
        if !Prefs.longEnabled {
            return false
        }
        return Prefs.longInterval - workedSinceLong <= TimeInterval(Prefs.postponeMinutes * 60)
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
        observeMenuTracking()
        observeSleep()
        refreshStatusText()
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
        clearAfterCall()
        presenter.hideWarning()
        refreshStatusText()
    }

    /// "Отложить" на напоминании после созвона или видео, когда ждал короткий перерыв
    func postponeShortBreak() {
        workedSinceShort = max(0, Prefs.shortInterval - TimeInterval(Prefs.shortPostponeMinutes * 60))
        clearAfterCall()
        presenter.hideWarning()
        refreshStatusText()
    }

    /// Крестик на напоминании: прячем его, но warningShown не сбрасываем,
    /// чтобы оно не появилось снова через секунду. Перерыв начнется по расписанию.
    func dismissWarning() {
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
        refreshStatusText()
    }

    // MARK: - Логика

    private func applyPause() {
        status = .paused
        warningShown = false
        clearAfterCall()
        presenter.hideWarning()
        refreshStatusText()
    }

    private func tick() {
        defer {
            refreshStatusText()
        }
        let now = Date()
        let delta = now.timeIntervalSince(lastTick)
        lastTick = now

        if presenter.isShowingBreak {
            status = .onBreak
            return
        }

        // Запасной вариант на случай, если уведомление о пробуждении не пришло:
        // между тиками прошло много времени - Мак спал. Если долго, это и есть перерыв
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
        checkBreaks(step: step)
    }

    private func checkBreaks(step: TimeInterval) {
        let longDue = Prefs.longEnabled && workedSinceLong >= Prefs.longInterval
        var shortDue = Prefs.shortEnabled && workedSinceShort >= Prefs.shortInterval
        if shortDue && !longDue && isLongSoon {
            // Длинный скоро, короткий пропускаем
            workedSinceShort = 0
            shortDue = false
        }
        let warningDue = Prefs.longEnabled && Prefs.warningEnabled && !warningShown
            && Prefs.longInterval - workedSinceLong <= Prefs.warningLead

        // Во время созвона или видео перерыв ждет.
        // Систему спрашиваем, только когда перерыв уже подошел, а не каждую секунду
        if longDue || shortDue || warningDue || afterCallKind != nil, let reason = busyReason() {
            status = reason
            presenter.hideWarning()
            if longDue || shortDue || afterCallKind != nil {
                breakWaited = true
            }
            clearAfterCall()
            return
        }

        // Созвон или видео закончились, а перерыв ждал. Не накрываем экран сразу:
        // показываем напоминание в углу и даем минуту дописать
        if breakWaited {
            breakWaited = false
            if longDue || shortDue {
                let kind: BreakKind = longDue ? .long : .short
                afterCallKind = kind
                afterCallCountdown = afterCallGrace
                presenter.showWarning(kind: kind, canPostpone: !Prefs.strictMode)
                return
            }
        }
        if afterCallKind == .short && longDue {
            // Пока ждали короткий, подошло время длинного - показываем длинный
            afterCallKind = .long
            presenter.showWarning(kind: .long, canPostpone: !Prefs.strictMode)
        }
        if let kind = afterCallKind {
            afterCallCountdown -= step
            if afterCallCountdown <= 0 {
                startBreak(kind)
            }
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
                presenter.showWarning(kind: .long, canPostpone: !Prefs.strictMode)
            }
        }

        if shortDue {
            startBreak(.short)
        }
    }

    /// Почему перерыв сейчас не начинать: созвон или видео. nil - можно начинать
    private func busyReason() -> SchedulerStatus? {
        if Prefs.pauseDuringCalls && CallMonitor.isMicrophoneInUse() {
            return .inCall
        }
        if Prefs.pauseDuringVideo && IdleMonitor.isSomeoneKeepingDisplayAwake() {
            return .watchingVideo
        }
        return nil
    }

    private func clearAfterCall() {
        afterCallKind = nil
        afterCallCountdown = 0
    }

    private func startBreak(_ kind: BreakKind) {
        warningShown = false
        breakWaited = false
        clearAfterCall()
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
        breakWaited = false
        clearAfterCall()
        presenter.hideWarning()
    }

    // MARK: - Сон Мака

    /// Следим за сном Мака. Пока он спит, приложение не работает,
    /// поэтому после пробуждения смотрим, сколько он проспал, и засчитываем это как перерыв
    private func observeSleep() {
        let center = NSWorkspace.shared.notificationCenter
        let willSleep = center.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.sleepStartedAt = Date()
            }
        }
        let didWake = center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.handleWake()
            }
        }
        sleepObservers = [willSleep, didWake]
    }

    private func handleWake() {
        guard let started = sleepStartedAt else {
            return
        }
        sleepStartedAt = nil
        lastTick = Date()

        // Если Мак уснул посреди перерыва, перерыв сам закончится на следующем тике - его отсчет идет по часам
        if presenter.isShowingBreak {
            return
        }
        let slept = Date().timeIntervalSince(started)
        if slept >= Prefs.idleReset {
            // Проспал дольше порога - это длинный перерыв
            resetCounters()
        } else if slept >= Prefs.shortDuration {
            // Проспал дольше короткого перерыва - короткий уже был
            workedSinceShort = 0
        }
        refreshStatusText()
    }

    // MARK: - Текст для меню

    /// Пока меню открыто, текст не трогаем: любое изменение пересобирает меню и закрывает подменю.
    /// Свежий текст подставится сразу, как меню закроется.
    private func refreshStatusText() {
        if isMenuOpen {
            return
        }
        let text = makeStatusText()
        if text != statusText {
            statusText = text
        }
    }

    /// Следим, открыто ли меню приложения. Уведомления приходят от всех меню приложения,
    /// но у нас других и нет - только меню в строке меню.
    private func observeMenuTracking() {
        let center = NotificationCenter.default
        // queue: .main - колбэк приходит на главном потоке, говорим об этом компилятору через assumeIsolated
        let began = center.addObserver(forName: NSMenu.didBeginTrackingNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.isMenuOpen = true
            }
        }
        let ended = center.addObserver(forName: NSMenu.didEndTrackingNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.isMenuOpen = false
                self?.refreshStatusText()
            }
        }
        menuObservers = [began, ended]
    }

    private func makeStatusText() -> String {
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
        case .watchingVideo:
            return String(localized: "Watching a video, the break will wait")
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
