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
        Exercise(title: "Влево-вправо", hint: "Медленно води глазами влево и вправо вслед за котиком. Голову не поворачивай.", motion: .leftRight),
        Exercise(title: "Вверх-вниз", hint: "Смотри вверх, потом вниз. Голова на месте.", motion: .upDown),
        Exercise(title: "Круги", hint: "Рисуй глазами большие круги.", motion: .circle),
        Exercise(title: "По диагонали", hint: "Переводи взгляд из одного угла в другой.", motion: .diagonal),
        Exercise(title: "Поморгай", hint: "Часто и легко поморгай.", motion: .blink),
        Exercise(title: "Закрой глаза", hint: "Закрой глаза и расслабься.", motion: .closed),
        Exercise(title: "Посмотри вдаль", hint: "Найди в окне что-нибудь далекое и смотри на него.", motion: .far),
        Exercise(title: "Зажмурься", hint: "Крепко зажмурься на пару секунд, потом открой глаза. Повтори.", motion: .squeeze),
    ]

    static let longBreak = Exercise(
        title: "Длинный перерыв",
        hint: "Встань, пройдись, разомнись и дай глазам отдохнуть.",
        motion: .sleep
    )
}
