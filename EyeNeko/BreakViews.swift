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
                        Button("Отложить на \(session.postponeMinutes) мин", action: onPostpone)
                    }
                    if session.canSkip {
                        Button("Пропустить", action: onSkip)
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
            return "\(total) сек"
        }
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

/// Предупреждение в углу экрана перед длинным перерывом
struct WarningView: View {
    let scheduler: BreakScheduler
    let canPostpone: Bool
    let onPostpone: () -> Void
    let onStartNow: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            CatView(motion: .leftRight)
                .frame(width: 60, height: 60)

            VStack(alignment: .leading, spacing: 6) {
                Text("Скоро длинный перерыв")
                    .font(.headline)
                Text("Через \(Int(scheduler.secondsUntilLong)) сек")
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                HStack {
                    if canPostpone {
                        Button("Отложить на \(Prefs.postponeMinutes) мин", action: onPostpone)
                    }
                    Button("Начать сейчас", action: onStartNow)
                }
                .controlSize(.small)
            }
        }
        .padding(14)
        .frame(width: 360, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
    }
}
