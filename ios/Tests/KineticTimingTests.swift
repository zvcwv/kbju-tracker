import Testing

@testable import KBJU

struct KineticTimingTests {
    @Test(arguments: [1, 4, 30])
    func everyWordAppearsInTime(wordCount: Int) {
        let timing = KineticTiming(wordCount: wordCount)

        for word in 0..<wordCount {
            #expect(timing.progress(word: word, elapsed: 0) == 0)
            #expect(timing.progress(word: word, elapsed: KineticTiming.total) > 0.999)
        }
    }

    @Test func wordsGoOneByOne() {
        let timing = KineticTiming(wordCount: 3)

        #expect(timing.progress(word: 0, elapsed: 0.03) > 0)
        #expect(timing.progress(word: 1, elapsed: 0.03) == 0)
        #expect(timing.progress(word: 1, elapsed: 0.05) > 0)
    }
}
