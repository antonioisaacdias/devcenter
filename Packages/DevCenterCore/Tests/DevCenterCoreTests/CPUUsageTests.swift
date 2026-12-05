import Testing

@testable import DevCenterCore

struct CPUUsageTests {
    private func ticks(user: UInt32, system: UInt32 = 0, idle: UInt32, nice: UInt32 = 0) -> CPUTicks {
        CPUTicks(user: user, system: system, idle: idle, nice: nice)
    }

    @Test func firstReadingHasNoUsage() {
        #expect(CPUUsage.usage(from: [], to: [ticks(user: 1, idle: 1)]) == nil)
    }

    @Test func halfBusyCoreIsFiftyPercent() throws {
        let usage = try #require(
            CPUUsage.usage(
                from: [ticks(user: 100, idle: 100)],
                to: [ticks(user: 150, idle: 150)]
            ))
        #expect(usage.totalPercent == 50)
        #expect(usage.perCorePercent == [50])
    }

    @Test func idleOnlyIsZero() throws {
        let usage = try #require(CPUUsage.usage(from: [ticks(user: 5, idle: 0)], to: [ticks(user: 5, idle: 100)]))
        #expect(usage.totalPercent == 0)
    }

    @Test func zeroDeltaIsZero() throws {
        let same = ticks(user: 5, idle: 5)
        let usage = try #require(CPUUsage.usage(from: [same], to: [same]))
        #expect(usage.totalPercent == 0)
    }

    @Test func totalWeighsEveryCore() throws {
        let usage = try #require(
            CPUUsage.usage(
                from: [ticks(user: 0, idle: 0), ticks(user: 0, idle: 0)],
                to: [ticks(user: 100, idle: 0), ticks(user: 0, idle: 100)]
            ))
        #expect(usage.perCorePercent == [100, 0])
        #expect(usage.totalPercent == 50)
    }

    @Test func wrappedCounterStillGivesPositiveDelta() throws {
        let usage = try #require(
            CPUUsage.usage(
                from: [ticks(user: UInt32.max - 9, idle: 0)],
                to: [ticks(user: 10, idle: 20)]
            ))
        #expect(usage.totalPercent == 50)
    }

    @Test func coreCountChangeHasNoUsage() {
        let one = [ticks(user: 1, idle: 1)]
        let two = [ticks(user: 1, idle: 1), ticks(user: 1, idle: 1)]
        #expect(CPUUsage.usage(from: one, to: two) == nil)
    }
}
