import Foundation

/// Как котик двигает глазами
nonisolated enum EyeMotion {
    case leftRight
    case upDown
    case circle
    case diagonal
    case blink
    case closed
    case far
    case squeeze
    case sleep
}

nonisolated struct Exercise {
    let title: String
    let hint: String
    let motion: EyeMotion
}

extension Exercise {
    /// Упражнения для коротких перерывов, показываются по кругу
    static let shortList: [Exercise] = [
        Exercise(title: String(localized: "Left and right"), hint: String(localized: "Slowly move your eyes left and right, following the cat. Keep your head still."), motion: .leftRight),
        Exercise(title: String(localized: "Up and down"), hint: String(localized: "Look up, then down. Keep your head still."), motion: .upDown),
        Exercise(title: String(localized: "Circles"), hint: String(localized: "Draw big circles with your eyes."), motion: .circle),
        Exercise(title: String(localized: "Diagonals"), hint: String(localized: "Move your gaze from one corner to the opposite one."), motion: .diagonal),
        Exercise(title: String(localized: "Blink"), hint: String(localized: "Blink quickly and lightly."), motion: .blink),
        Exercise(title: String(localized: "Close your eyes"), hint: String(localized: "Close your eyes and relax."), motion: .closed),
        Exercise(title: String(localized: "Near and far"), hint: String(localized: "Look at your fingertip near your nose, then at the farthest corner of the room. Switch back and forth."), motion: .far),
        Exercise(title: String(localized: "Squeeze"), hint: String(localized: "Squeeze your eyes shut for a couple of seconds, then open them. Repeat."), motion: .squeeze),
    ]

    static let longBreak = Exercise(
        title: String(localized: "Long break"),
        hint: String(localized: "Stand up, walk around, stretch and let your eyes rest."),
        motion: .sleep
    )
}
