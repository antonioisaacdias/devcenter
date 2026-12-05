import Testing

@testable import DevCenterCore

struct MemoryUsageTests {
    @Test func usedIsAppPlusWiredPlusCompressed() {
        let usage = MemoryUsage.fromPages(
            pageSize: 10,
            internalPages: 50,
            purgeablePages: 10,
            wiredPages: 20,
            compressedPages: 5,
            totalBytes: 1_000,
            swapUsedBytes: 0,
            pressure: .normal
        )
        #expect(usage.appBytes == 400)
        #expect(usage.usedBytes == 650)
        #expect(usage.fraction(of: usage.usedBytes) == 0.65)
        #expect(usage.freeBytes == 350)
    }

    @Test func purgeableLargerThanInternalGivesZeroApp() {
        let usage = MemoryUsage.fromPages(
            pageSize: 10, internalPages: 1, purgeablePages: 5, wiredPages: 0,
            compressedPages: 0, totalBytes: 100, swapUsedBytes: 0, pressure: nil
        )
        #expect(usage.appBytes == 0)
    }

    @Test(arguments: [(Int32(1), MemoryPressure.normal), (2, .warning), (4, .critical)])
    func kernelLevelsMapToPressure(level: Int32, expected: MemoryPressure) {
        #expect(MemoryPressure(kernelLevel: level) == expected)
    }

    @Test func unknownKernelLevelIsNil() {
        #expect(MemoryPressure(kernelLevel: 3) == nil)
    }
}
