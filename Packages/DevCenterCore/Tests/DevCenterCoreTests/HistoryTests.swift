import Testing

@testable import DevCenterCore

struct HistoryTests {
    @Test func keepsOnlyTheNewestElements() {
        var values = [1, 2, 3]
        values.append(4, keepingLast: 3)
        #expect(values == [2, 3, 4])
    }

    @Test func growsUntilTheLimit() {
        var values: [Int] = []
        values.append(1, keepingLast: 3)
        values.append(2, keepingLast: 3)
        #expect(values == [1, 2])
    }
}
