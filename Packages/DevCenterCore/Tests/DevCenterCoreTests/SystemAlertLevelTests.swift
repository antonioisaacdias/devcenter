import Testing

@testable import DevCenterCore

struct SystemAlertLevelTests {
    private let standard = AlertThresholds(
        cpuElevatedPercent: 80,
        cpuCriticalPercent: 95,
        windowSeconds: 10,
        memoryPressureRule: .warningAndCritical
    )
    private let windowSamples = 10

    private func history(_ value: Double, count: Int = 10) -> [Double] {
        Array(repeating: value, count: count)
    }

    private func level(_ cpuHistory: [Double], _ pressure: MemoryPressure?) -> SystemAlertLevel {
        SystemAlertLevel.level(
            cpuHistory: cpuHistory, pressure: pressure, thresholds: standard, windowSamples: windowSamples)
    }

    @Test func calmMachineIsNormal() {
        #expect(level(history(20), .normal) == .normal)
    }

    @Test func sustainedHighCPUIsElevated() {
        #expect(level(history(85), .normal) == .elevated)
    }

    @Test func sustainedSaturatedCPUIsCritical() {
        #expect(level(history(97), nil) == .critical)
    }

    @Test func shortSpikeIsIgnored() {
        #expect(level(history(10, count: 9) + [100], .normal) == .normal)
    }

    @Test func notEnoughSamplesIsNormal() {
        #expect(level(history(99, count: 3), nil) == .normal)
    }

    @Test func memoryPressureRaisesLevel() {
        #expect(level([], .warning) == .elevated)
        #expect(level(history(85), .critical) == .critical)
    }

    @Test(arguments: [
        (MemoryPressureRule.ignore, MemoryPressure.critical, SystemAlertLevel.normal),
        (.criticalOnly, .warning, .normal),
        (.criticalOnly, .critical, .critical),
        (.warningAndCritical, .warning, .elevated),
        (.warningAndCritical, .normal, .normal),
    ])
    func pressureRuleDecidesWhichLevelsCount(
        rule: MemoryPressureRule, pressure: MemoryPressure, expected: SystemAlertLevel
    ) {
        #expect(SystemAlertLevel.pressureLevel(pressure, rule: rule) == expected)
    }
}

struct AlertThresholdsTests {
    private func thresholds(elevated: Int = 80, critical: Int = 95, window: Int = 10) -> AlertThresholds {
        AlertThresholds(
            cpuElevatedPercent: elevated, cpuCriticalPercent: critical, windowSeconds: window,
            memoryPressureRule: .ignore)
    }

    @Test func windowIsConvertedToSamples() {
        #expect(thresholds(window: 30).windowSamples(sampleInterval: .seconds(5)) == 6)
    }

    @Test func windowNeverExceedsHistory() {
        #expect(thresholds(window: 60).windowSamples(sampleInterval: .milliseconds(500)) == History.length)
    }

    @Test func windowIsAtLeastOneSample() {
        #expect(thresholds(window: 5).windowSamples(sampleInterval: .seconds(10)) == 1)
    }

    @Test func criticalNeverBelowElevated() {
        #expect(thresholds(elevated: 90, critical: 70).cpuCriticalPercent == 90)
    }

    @Test func outOfRangeInputIsClamped() {
        let clamped = thresholds(elevated: -5, critical: 400, window: 7)
        #expect(clamped.cpuElevatedPercent == Double(AlertThresholds.minimumCPUPercent))
        #expect(clamped.cpuCriticalPercent == Double(AlertThresholds.maximumCPUPercent))
        #expect(clamped.window == .seconds(AlertThresholds.defaultWindowSeconds))
    }
}
