import Testing

@testable import DevCenterCore

struct NetworkRateTests {
    private func counters(_ name: String = "en0", received: UInt64, sent: UInt64) -> InterfaceCounters {
        InterfaceCounters(interfaceName: name, receivedBytes: received, sentBytes: sent)
    }

    @Test func dividesByRealElapsedTime() throws {
        let rate = try #require(
            NetworkRate.rate(
                previous: counters(received: 1_000, sent: 100),
                current: counters(received: 3_000, sent: 300),
                elapsed: .seconds(2)
            ))
        #expect(rate.downloadBytesPerSecond == 1_000)
        #expect(rate.uploadBytesPerSecond == 100)
    }

    @Test func counterResetCountsAsZero() throws {
        let rate = try #require(
            NetworkRate.rate(
                previous: counters(received: 5_000, sent: 5_000),
                current: counters(received: 10, sent: 6_000),
                elapsed: .seconds(1)
            ))
        #expect(rate.downloadBytesPerSecond == 0)
        #expect(rate.uploadBytesPerSecond == 1_000)
    }

    @Test func interfaceChangeHasNoRate() {
        let rate = NetworkRate.rate(
            previous: counters("en0", received: 0, sent: 0),
            current: counters("en1", received: 10, sent: 10),
            elapsed: .seconds(1)
        )
        #expect(rate == nil)
    }

    @Test func zeroElapsedHasNoRate() {
        let same = counters(received: 1, sent: 1)
        #expect(NetworkRate.rate(previous: same, current: same, elapsed: .zero) == nil)
    }
}
