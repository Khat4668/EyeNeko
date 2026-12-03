import Foundation
import SwiftUI

/// Перерыв: затемнение на весь экран, на главном мониторе - карточка с котиком.
/// Короткий перерыв затемняет слегка, длинный - почти полностью.
struct BreakOverlayView: View {
    let session: BreakSession
    let isMainScreen: Bool
    let onSkip: () -> Void
    let onPostpone: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(session.kind == .long ? 0.85 : 0.55)
            SakuraPetalsView(count: session.kind == .long ? 18 : 10)

            if isMainScreen {
                BreakCard(session: session, onSkip: onSkip, onPostpone: onPostpone)
            }
        }
        .ignoresSafeArea()
    }
}

struct BreakCard: View {
    let session: BreakSession
    let onSkip: () -> Void
    let onPostpone: () -> Void

    @State private var appeared = false

    private var isLong: Bool {
        return session.kind == .long
    }

    var body: some View {
        VStack(spacing: 16) {
            CatView(motion: session.exercise.motion)
                .frame(width: isLong ? 240 : 200, height: isLong ? 240 : 200)

            Text(session.exercise.title)
                .font(.system(size: isLong ? 34 : 26, weight: .bold))

            Text(session.exercise.hint)
                .font(.title3)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            Text(timeText)
                .font(.system(size: isLong ? 56 : 40, weight: .light, design: .rounded))
                .monospacedDigit()
                .contentTransition(.numericText(countsDown: true))
                .animation(.snappy(duration: 0.35), value: timeText)

            // Полоска убывает плавно, без рывков раз в секунду
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.12))
                    Capsule()
                        .fill(Color.accentColor)
                        .frame(width: geometry.size.width * progress)
                }
            }
            .frame(height: 6)
            .animation(.linear(duration: 1), value: progress)

            if session.canPostpone || session.canSkip {
                HStack(spacing: 12) {
                    if session.canPostpone {
                        Button("Postpone \(session.postponeMinutes) min", action: onPostpone)
                    }
                    if session.canSkip {
                        Button("Skip", action: onSkip)
                    }
                }
                .controlSize(.large)
            }
        }
        .padding(32)
        .frame(width: 440)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 28))
        .environment(\.colorScheme, .dark)
        .scaleEffect(appeared ? 1 : 0.94)
        .opacity(appeared ? 1 : 0)
        .onAppear {
            withAnimation(.spring(duration: 0.5, bounce: 0.2)) {
                appeared = true
            }
        }
    }

    private var progress: Double {
        if session.total <= 0 {
            return 0
        }
        return min(1, max(0, session.remaining / session.total))
    }

    private var timeText: String {
        let total = max(0, Int(session.remaining))
        if session.kind == .short {
            return String(localized: "\(total) sec")
        }
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

/// Напоминание в углу экрана: перед длинным перерывом и после созвона перед любым.
/// Крестик в левом верхнем углу, как у системных уведомлений macOS.
/// Закрытие только прячет напоминание, сам перерыв начнется по расписанию.
struct WarningView: View {
    let scheduler: BreakScheduler
    let kind: BreakKind
    let canPostpone: Bool
    let onPostpone: () -> Void
    let onStartNow: () -> Void
    let onClose: () -> Void

    private var postponeMinutes: Int {
        return kind == .long ? Prefs.postponeMinutes : Prefs.shortPostponeMinutes
    }

    /// Запас вокруг карточки, чтобы крестик мог выступать за ее угол
    static let closeInset: CGFloat = 8

    var body: some View {
        card
            .overlay(alignment: .topLeading) {
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(.secondary)
                        .frame(width: 18, height: 18)
                        .background(.regularMaterial, in: Circle())
                        .overlay(Circle().strokeBorder(Color.primary.opacity(0.15), lineWidth: 0.5))
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .help("Close")
                .accessibilityLabel("Close")
                .offset(x: -Self.closeInset, y: -Self.closeInset)
            }
            .padding(Self.closeInset)
    }

    private var card: some View {
        HStack(spacing: 12) {
            CatView(motion: .leftRight)
                .frame(width: 60, height: 60)

            VStack(alignment: .leading, spacing: 6) {
                // Через if, а не тернарник: тернарник из строк дает String, и перевод бы не подхватился
                if kind == .long {
                    Text("Long break soon")
                        .font(.headline)
                } else {
                    Text("Short break soon")
                        .font(.headline)
                }
                Text("In \(Int(scheduler.warningSeconds)) sec")
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                HStack {
                    if canPostpone {
                        Button("Postpone \(postponeMinutes) min", action: onPostpone)
                    }
                    Button("Start now", action: onStartNow)
                }
                .controlSize(.small)
            }
        }
        .padding(14)
        .frame(width: 360, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
    }
}
