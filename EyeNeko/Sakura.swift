import Foundation
import SwiftUI

/// Медленно падающие лепестки сакуры на фоне перерыва
struct SakuraPetalsView: View {
    let count: Int

    var body: some View {
        TimelineView(.animation) { timeline in
            let painter = SakuraPainter(time: timeline.date.timeIntervalSinceReferenceDate, count: count)
            Canvas { context, size in
                painter.draw(in: &context, size: size)
            }
        }
        .allowsHitTesting(false)
    }
}

nonisolated struct SakuraPainter {
    let time: TimeInterval
    let count: Int

    private let petalColor = Color(red: 1.0, green: 0.76, blue: 0.83)

    func draw(in context: inout GraphicsContext, size: CGSize) {
        for index in 0..<count {
            // Псевдослучайные, но постоянные для каждого лепестка числа
            let seed = Double(index + 1) * 12.9898
            let r1 = fract(sin(seed) * 43758.5453)
            let r2 = fract(sin(seed * 1.7) * 23421.631)
            let r3 = fract(sin(seed * 2.3) * 12345.678)

            // Лепесток пролетает экран за 25-50 секунд
            let speed = 0.02 + r2 * 0.02
            let progress = fract(time * speed + r3)
            let y = -20 + progress * (size.height + 40)
            let x = r1 * size.width + sin(time * (0.4 + r2 * 0.4) + seed) * 40
            let angle = time * (0.5 + r3) + seed

            var petal = context
            petal.translateBy(x: x, y: y)
            petal.rotate(by: .radians(angle))
            petal.opacity = 0.5
            let shape = Path(ellipseIn: CGRect(x: -7, y: -4, width: 14, height: 8))
            petal.fill(shape, with: .color(petalColor))
        }
    }

    private func fract(_ value: Double) -> Double {
        return value - floor(value)
    }
}
