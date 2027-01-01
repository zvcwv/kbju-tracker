/// Как нарисовать кольцо для доли от цели. Отдельно от экрана, чтобы проверить тестом.
struct RingLayout: Equatable {
    let progress: Double

    /// Закрашенная часть круга. После 100 % закрашен весь.
    var arc: Double { min(max(progress, 0), 1) }

    /// Где голова кольца, в долях круга. На втором витке она снова идёт от верха.
    var head: Double { max(progress, 0).truncatingRemainder(dividingBy: 1) }

    /// Поворот градиента. После 100 % он едет за головой, и светлый хвост остаётся позади неё.
    var turn: Double { progress > 1 ? head : 0 }

    /// Тень отделяет голову от начала кольца, когда она до него дошла. Появляется плавно.
    var shadow: Double { min(max((progress - 0.9) / 0.1, 0), 1) }
}
