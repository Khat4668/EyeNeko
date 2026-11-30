import Foundation
import SwiftUI

/// Котик, который показывает упражнения. Рисуется кодом, без картинок.
struct CatView: View {
    let motion: EyeMotion

    var body: some View {
        TimelineView(.animation) { timeline in
            let painter = CatPainter(motion: motion, time: timeline.date.timeIntervalSinceReferenceDate)
            Canvas { context, size in
                let scale = min(size.width, size.height) / 200
                context.translateBy(x: (size.width - 200 * scale) / 2, y: (size.height - 200 * scale) / 2)
                context.scaleBy(x: scale, y: scale)
                painter.draw(in: &context)
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

nonisolated struct EyeLook {
    var closed = false
    var squeeze = false
    var dx = 0.0
    var dy = 0.0
    var pupil = 8.0
}

/// Рисование котика в координатах 200x200
nonisolated struct CatPainter {
    let motion: EyeMotion
    let time: TimeInterval

    // Трехцветная кошка (мике-нэко): белая с рыжим и темным пятном
    let fur = Color(red: 0.99, green: 0.97, blue: 0.94)
    let patchOrange = Color(red: 0.96, green: 0.63, blue: 0.32)
    let patchDark = Color(red: 0.30, green: 0.24, blue: 0.21)
    let line = Color(red: 0.27, green: 0.18, blue: 0.13)
    let pink = Color(red: 0.98, green: 0.62, blue: 0.66)
    let collarRed = Color(red: 0.84, green: 0.18, blue: 0.20)
    let bellGold = Color(red: 0.97, green: 0.78, blue: 0.28)

    func draw(in context: inout GraphicsContext) {
        drawEars(&context)
        drawHead(&context)
        drawEyes(&context)
        drawFace(&context)
        drawCollar(&context)
        if case .sleep = motion {
            drawSleepZ(&context)
        }
    }

    private func drawEars(_ c: inout GraphicsContext) {
        for side in [-1.0, 1.0] {
            var ear = Path()
            ear.move(to: CGPoint(x: 100 + side * 64, y: 80))
            ear.addLine(to: CGPoint(x: 100 + side * 54, y: 18))
            ear.addLine(to: CGPoint(x: 100 + side * 14, y: 52))
            ear.closeSubpath()
            c.fill(ear, with: .color(side < 0 ? patchOrange : patchDark))
            c.stroke(ear, with: .color(line), style: StrokeStyle(lineWidth: 3, lineJoin: .round))

            var inner = Path()
            inner.move(to: CGPoint(x: 100 + side * 55, y: 66))
            inner.addLine(to: CGPoint(x: 100 + side * 50, y: 34))
            inner.addLine(to: CGPoint(x: 100 + side * 30, y: 52))
            inner.closeSubpath()
            c.fill(inner, with: .color(pink))
        }
    }

    private func drawHead(_ c: inout GraphicsContext) {
        let head = Path(ellipseIn: CGRect(x: 28, y: 40, width: 144, height: 130))
        c.fill(head, with: .color(fur))

        // Пятна, обрезанные по форме головы
        var patches = c
        patches.clip(to: head)
        patches.fill(Path(ellipseIn: CGRect(x: 14, y: 26, width: 84, height: 78)), with: .color(patchOrange))
        patches.fill(Path(ellipseIn: CGRect(x: 120, y: 32, width: 64, height: 50)), with: .color(patchDark))

        c.stroke(head, with: .color(line), lineWidth: 3)
    }

    private func eyeLook() -> EyeLook {
        var look = EyeLook()
        let t = time
        var canBlinkNaturally = false

        switch motion {
        case .leftRight:
            look.dx = sin(t * 1.6)
            canBlinkNaturally = true
        case .upDown:
            look.dy = sin(t * 1.6)
            canBlinkNaturally = true
        case .circle:
            look.dx = cos(t * 1.8)
            look.dy = sin(t * 1.8)
            canBlinkNaturally = true
        case .diagonal:
            let s = sin(t * 1.6)
            look.dx = s
            look.dy = Int(t / 4).isMultiple(of: 2) ? s : -s
            canBlinkNaturally = true
        case .blink:
            look.closed = t.truncatingRemainder(dividingBy: 0.7) < 0.2
        case .closed, .sleep:
            look.closed = true
        case .far:
            look.pupil = 6 + 3 * sin(t * 1.2)
            canBlinkNaturally = true
        case .squeeze:
            look.squeeze = t.truncatingRemainder(dividingBy: 3) < 1.6
        }

        if canBlinkNaturally && t.truncatingRemainder(dividingBy: 4) < 0.15 {
            look.closed = true
        }
        return look
    }

    private func drawEyes(_ c: inout GraphicsContext) {
        let look = eyeLook()
        for cx in [74.0, 126.0] {
            if look.squeeze {
                // Левый глаз ">", правый "<"
                let dir: Double = cx < 100 ? 1 : -1
                var path = Path()
                path.move(to: CGPoint(x: cx - 12 * dir, y: 90))
                path.addLine(to: CGPoint(x: cx + 10 * dir, y: 100))
                path.addLine(to: CGPoint(x: cx - 12 * dir, y: 110))
                c.stroke(path, with: .color(line), style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
            } else if look.closed {
                var path = Path()
                path.move(to: CGPoint(x: cx - 15, y: 100))
                path.addQuadCurve(to: CGPoint(x: cx + 15, y: 100), control: CGPoint(x: cx, y: 111))
                c.stroke(path, with: .color(line), style: StrokeStyle(lineWidth: 4, lineCap: .round))
            } else {
                let white = Path(ellipseIn: CGRect(x: cx - 18, y: 82, width: 36, height: 38))
                c.fill(white, with: .color(.white))
                c.stroke(white, with: .color(line), lineWidth: 3)

                let px = cx + look.dx * 8
                let py = 101 + look.dy * 9
                let r = look.pupil
                let pupil = Path(ellipseIn: CGRect(x: px - r, y: py - r * 1.2, width: r * 2, height: r * 2.4))
                c.fill(pupil, with: .color(line))
                let glint = Path(ellipseIn: CGRect(x: px - r * 0.3 - 2, y: py - r * 0.9, width: 4, height: 4))
                c.fill(glint, with: .color(.white))
            }
        }
    }

    private func drawFace(_ c: inout GraphicsContext) {
        // Щечки
        for cx in [58.0, 142.0] {
            let cheek = Path(ellipseIn: CGRect(x: cx - 9, y: 120, width: 18, height: 10))
            c.fill(cheek, with: .color(pink.opacity(0.55)))
        }

        // Нос
        var nose = Path()
        nose.move(to: CGPoint(x: 93, y: 121))
        nose.addLine(to: CGPoint(x: 107, y: 121))
        nose.addLine(to: CGPoint(x: 100, y: 129))
        nose.closeSubpath()
        c.fill(nose, with: .color(pink))
        c.stroke(nose, with: .color(line), style: StrokeStyle(lineWidth: 2, lineJoin: .round))

        // Рот
        var mouth = Path()
        mouth.move(to: CGPoint(x: 100, y: 129))
        mouth.addQuadCurve(to: CGPoint(x: 88, y: 136), control: CGPoint(x: 95, y: 139))
        mouth.move(to: CGPoint(x: 100, y: 129))
        mouth.addQuadCurve(to: CGPoint(x: 112, y: 136), control: CGPoint(x: 105, y: 139))
        c.stroke(mouth, with: .color(line), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))

        // Усы
        for side in [-1.0, 1.0] {
            var whiskers = Path()
            whiskers.move(to: CGPoint(x: 100 + side * 30, y: 127))
            whiskers.addLine(to: CGPoint(x: 100 + side * 70, y: 120))
            whiskers.move(to: CGPoint(x: 100 + side * 30, y: 134))
            whiskers.addLine(to: CGPoint(x: 100 + side * 70, y: 138))
            c.stroke(whiskers, with: .color(line.opacity(0.7)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
        }
    }

    /// Красный ошейник с золотым колокольчиком, как у манэки-нэко
    private func drawCollar(_ c: inout GraphicsContext) {
        var collar = Path()
        collar.move(to: CGPoint(x: 54, y: 155))
        collar.addQuadCurve(to: CGPoint(x: 146, y: 155), control: CGPoint(x: 100, y: 184))
        c.stroke(collar, with: .color(collarRed), style: StrokeStyle(lineWidth: 8, lineCap: .round))

        let swing = sin(time * 2.2) * 1.5
        let bell = Path(ellipseIn: CGRect(x: 92 + swing, y: 164, width: 16, height: 16))
        c.fill(bell, with: .color(bellGold))
        c.stroke(bell, with: .color(line), lineWidth: 2)

        var details = Path()
        details.move(to: CGPoint(x: 93 + swing, y: 171))
        details.addLine(to: CGPoint(x: 107 + swing, y: 171))
        details.move(to: CGPoint(x: 100 + swing, y: 174))
        details.addLine(to: CGPoint(x: 100 + swing, y: 179))
        c.stroke(details, with: .color(line), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
    }

    /// Буквы "Z", которые улетают вверх, пока котик спит
    private func drawSleepZ(_ c: inout GraphicsContext) {
        for index in 0..<3 {
            let phase = (time * 0.4 + Double(index) / 3).truncatingRemainder(dividingBy: 1)
            let size = 10 + phase * 14
            let x = 150 + phase * 34
            let y = 62 - phase * 56

            var z = Path()
            z.move(to: CGPoint(x: x, y: y))
            z.addLine(to: CGPoint(x: x + size, y: y))
            z.addLine(to: CGPoint(x: x, y: y + size))
            z.addLine(to: CGPoint(x: x + size, y: y + size))
            c.stroke(z, with: .color(Color.white.opacity(1 - phase)), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
        }
    }
}

#Preview {
    CatView(motion: .circle)
        .frame(width: 240, height: 240)
        .padding()
}
