import AppKit

/// Иконка для строки меню: силуэт кошачьей мордочки с прорезанными глазами.
/// Шаблонная картинка - macOS сама красит ее под светлую или темную строку меню.
enum MenuBarIcon {
    static let awake = makeImage(sleeping: false)
    static let sleeping = makeImage(sleeping: true)

    private static func makeImage(sleeping: Bool) -> NSImage {
        let image = NSImage(size: NSSize(width: 20, height: 18), flipped: true) { _ in
            NSColor.black.setFill()
            NSColor.black.setStroke()

            // Голова и уши одним силуэтом
            let silhouette = NSBezierPath(ovalIn: NSRect(x: 2, y: 4.5, width: 16, height: 12.5))
            let leftEar = NSBezierPath()
            leftEar.move(to: NSPoint(x: 2.6, y: 9.5))
            leftEar.line(to: NSPoint(x: 3.6, y: 1))
            leftEar.line(to: NSPoint(x: 9, y: 5.4))
            leftEar.close()
            let rightEar = NSBezierPath()
            rightEar.move(to: NSPoint(x: 17.4, y: 9.5))
            rightEar.line(to: NSPoint(x: 16.4, y: 1))
            rightEar.line(to: NSPoint(x: 11, y: 5.4))
            rightEar.close()
            silhouette.fill()
            leftEar.fill()
            rightEar.fill()

            // Глаза и нос вырезаем прозрачными
            NSGraphicsContext.current?.compositingOperation = .clear
            if sleeping {
                for x in [5.2, 11.3] {
                    let eye = NSBezierPath()
                    eye.move(to: NSPoint(x: x, y: 10.4))
                    eye.curve(to: NSPoint(x: x + 3.5, y: 10.4),
                              controlPoint1: NSPoint(x: x + 0.8, y: 12.2),
                              controlPoint2: NSPoint(x: x + 2.7, y: 12.2))
                    eye.lineWidth = 1.3
                    eye.lineCapStyle = .round
                    eye.stroke()
                }
            } else {
                NSBezierPath(ovalIn: NSRect(x: 5.4, y: 8.6, width: 2.8, height: 3.4)).fill()
                NSBezierPath(ovalIn: NSRect(x: 11.8, y: 8.6, width: 2.8, height: 3.4)).fill()
            }
            let nose = NSBezierPath()
            nose.move(to: NSPoint(x: 9, y: 13.2))
            nose.line(to: NSPoint(x: 11, y: 13.2))
            nose.line(to: NSPoint(x: 10, y: 14.4))
            nose.close()
            nose.fill()

            NSGraphicsContext.current?.compositingOperation = .sourceOver
            return true
        }
        image.isTemplate = true
        return image
    }
}
