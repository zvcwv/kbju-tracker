import Testing

@testable import KBJU

struct RingLayoutTests {
    @Test func emptyAndPartialRing() {
        #expect(RingLayout(progress: 0).arc == 0)
        #expect(RingLayout(progress: -1).arc == 0)
        let half = RingLayout(progress: 0.5)
        #expect(half.arc == 0.5)
        #expect(half.head == 0.5)
        #expect(half.turn == 0)
        #expect(half.shadow == 0)
    }

    @Test func secondLapStartsFromTheTop() {
        let ring = RingLayout(progress: 1.25)

        #expect(ring.arc == 1)
        #expect(ring.head == 0.25)
        #expect(ring.turn == 0.25)
        #expect(ring.shadow == 1)
    }

    /// Около 100 % ничего не прыгает: чуть меньше и чуть больше выглядят почти одинаково.
    @Test func nothingJumpsAtTheGoal() {
        let before = RingLayout(progress: 0.999)
        let after = RingLayout(progress: 1.001)

        #expect(abs(before.arc - after.arc) < 0.01)
        #expect(abs(before.turn - after.turn) < 0.01)
        #expect(abs(before.shadow - after.shadow) < 0.02)
        // Голова прошла полный круг: 0,999 и 0,001 это соседние точки.
        #expect(abs(before.head - 1 - after.head) < 0.01)
    }
}
