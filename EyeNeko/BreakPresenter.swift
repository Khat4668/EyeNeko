import AppKit
import SwiftUI
import Observation

/// Данные текущего перерыва, на них смотрят окна
@Observable
final class BreakSession {
    let kind: BreakKind
    let exercise: Exercise
    let total: TimeInterval
    let canSkip: Bool
    let canPostpone: Bool
    let postponeMinutes: Int
    var remaining: TimeInterval
    /// Когда перерыв закончится. Остаток считаем от него, а не вычитаем по секунде:
    /// если Мак уснет во время перерыва, после пробуждения отсчет не продолжится с места, где застыл
    let endDate: Date

    init(kind: BreakKind, exercise: Exercise, total: TimeInterval, canSkip: Bool, canPostpone: Bool, postponeMinutes: Int) {
        self.kind = kind
        self.exercise = exercise
        self.total = total
        self.canSkip = canSkip
        self.canPostpone = canPostpone
        self.postponeMinutes = postponeMinutes
        self.remaining = total
        self.endDate = Date().addingTimeInterval(total)
    }

    /// Пересчитывает остаток по часам
    func updateRemaining() {
        remaining = max(0, endDate.timeIntervalSinceNow.rounded(.up))
    }
}

/// Окно без рамки, которое может принимать клавиатуру
final class BreakWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

/// Показывает и прячет окна перерывов и предупреждение.
/// Любой перерыв - это затемнение поверх всех окон на всех мониторах.
/// Закрыть его можно только кнопками "Пропустить" или "Отложить".
final class BreakPresenter {
    var onBreakFinished: ((BreakKind) -> Void)?
    var onBreakPostponed: ((BreakKind) -> Void)?

    private(set) var session: BreakSession?
    private var windows: [NSWindow] = []
    private var warningPanel: NSPanel?
    private var countdownTask: Task<Void, Never>?
    private var exerciseIndex = 0
    private var isStrictLock = false
    private var previousApp: NSRunningApplication?

    var isShowingBreak: Bool {
        return session != nil
    }

    // MARK: - Перерывы

    func show(_ kind: BreakKind) {
        if session != nil {
            return
        }
        let strict = Prefs.strictMode
        let exercise: Exercise
        let duration: TimeInterval
        let postponeMinutes: Int
        if kind == .short {
            exercise = Exercise.shortList[exerciseIndex % Exercise.shortList.count]
            exerciseIndex += 1
            duration = Prefs.shortDuration
            postponeMinutes = Prefs.shortPostponeMinutes
        } else {
            exercise = Exercise.longBreak
            duration = Prefs.longDuration
            postponeMinutes = Prefs.postponeMinutes
        }

        let newSession = BreakSession(
            kind: kind,
            exercise: exercise,
            total: duration,
            canSkip: !strict,
            canPostpone: !strict,
            postponeMinutes: postponeMinutes
        )
        session = newSession
        showOverlay(newSession, strict: strict)

        countdownTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard let self, let current = self.session else {
                    return
                }
                current.updateRemaining()
                self.keepOnTop()
                if current.remaining <= 0 {
                    self.finish(completed: true)
                    return
                }
            }
        }
    }

    func skip() {
        finish(completed: false)
    }

    func postpone() {
        guard let current = session else {
            return
        }
        close()
        onBreakPostponed?(current.kind)
    }

    private func finish(completed: Bool) {
        guard let current = session else {
            return
        }
        close()
        if completed && Prefs.soundEnabled {
            NSSound(named: "Glass")?.play()
        }
        onBreakFinished?(current.kind)
    }

    private func close() {
        countdownTask?.cancel()
        countdownTask = nil

        // Плавно гасим окна, потом убираем
        let closing = windows
        windows = []
        for window in closing {
            window.ignoresMouseEvents = true
        }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.3
            for window in closing {
                window.animator().alphaValue = 0
            }
        }
        Task {
            try? await Task.sleep(for: .milliseconds(350))
            for window in closing {
                window.orderOut(nil)
            }
        }

        if isStrictLock {
            NSApp.presentationOptions = []
            isStrictLock = false
        }
        session = nil

        // Возвращаем фокус в приложение, где человек работал до перерыва
        previousApp?.activate(options: [])
        previousApp = nil
    }

    private func showOverlay(_ session: BreakSession, strict: Bool) {
        let frontmost = NSWorkspace.shared.frontmostApplication
        if frontmost?.bundleIdentifier != Bundle.main.bundleIdentifier {
            previousApp = frontmost
        }

        let mainScreen = Self.screenWithMouse()
        var created: [NSWindow] = []

        for screen in NSScreen.screens {
            let view = BreakOverlayView(
                session: session,
                isMainScreen: screen == mainScreen,
                onSkip: { [weak self] in
                    self?.skip()
                },
                onPostpone: { [weak self] in
                    self?.postpone()
                }
            )
            let window = BreakWindow(
                contentRect: screen.frame,
                styleMask: [.borderless],
                backing: .buffered,
                defer: false
            )
            window.contentView = NSHostingView(rootView: view)
            window.isOpaque = false
            window.backgroundColor = .clear
            window.level = .screenSaver
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
            window.isReleasedWhenClosed = false
            window.alphaValue = 0
            window.setFrame(screen.frame, display: true)
            window.orderFrontRegardless()
            if screen == mainScreen {
                window.makeKey()
            }
            created.append(window)
        }
        windows = created

        // Плавное появление
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.5
            for window in created {
                window.animator().alphaValue = 1
            }
        }

        // Забираем фокус, чтобы клавиатура не уходила в рабочее окно
        NSApp.activate()
        if strict {
            // Прячем док и меню и отключаем Cmd+Tab на время перерыва
            NSApp.presentationOptions = [.hideDock, .hideMenuBar, .disableProcessSwitching, .disableHideApplication]
            isStrictLock = true
        }
    }

    private func keepOnTop() {
        for window in windows {
            window.orderFrontRegardless()
        }
        if isStrictLock {
            NSApp.activate()
        }
    }

    // MARK: - Напоминание перед перерывом

    func showWarning(kind: BreakKind, canPostpone: Bool) {
        hideWarning()
        let view = WarningView(
            scheduler: BreakScheduler.shared,
            kind: kind,
            canPostpone: canPostpone,
            onPostpone: {
                if kind == .long {
                    BreakScheduler.shared.postponeLongBreak()
                } else {
                    BreakScheduler.shared.postponeShortBreak()
                }
            },
            onStartNow: {
                BreakScheduler.shared.startNow(kind)
            },
            onClose: {
                BreakScheduler.shared.dismissWarning()
            }
        )
        let hosting = NSHostingView(rootView: view)
        let size = hosting.fittingSize

        let panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.contentView = hosting
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isReleasedWhenClosed = false
        panel.becomesKeyOnlyIfNeeded = true

        // У вью есть прозрачный запас под крестик, учитываем его, чтобы карточка стояла в 16 pt от края
        let frame = Self.screenWithMouse().visibleFrame
        let margin = 16 - WarningView.closeInset
        panel.setFrameOrigin(NSPoint(x: frame.maxX - size.width - margin, y: frame.maxY - size.height - margin))
        panel.orderFrontRegardless()
        warningPanel = panel
    }

    func hideWarning() {
        warningPanel?.orderOut(nil)
        warningPanel = nil
    }

    // MARK: - Вспомогательное

    private static func screenWithMouse() -> NSScreen {
        let mouse = NSEvent.mouseLocation
        for screen in NSScreen.screens {
            if NSMouseInRect(mouse, screen.frame, false) {
                return screen
            }
        }
        return NSScreen.main ?? NSScreen.screens[0]
    }
}
