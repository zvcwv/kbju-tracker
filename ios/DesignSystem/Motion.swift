import SwiftUI

/// Пружины из docs/DESIGN.md.
enum Motion {
    static let snappy = Animation.spring(response: 0.32, dampingFraction: 0.82)
    static let smooth = Animation.spring(response: 0.48, dampingFraction: 0.90)
    static let ring = Animation.spring(response: 0.90, dampingFraction: 0.85)
}
