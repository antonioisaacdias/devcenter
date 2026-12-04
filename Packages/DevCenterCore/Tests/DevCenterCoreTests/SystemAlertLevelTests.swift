import Testing
@testable import DevCenterCore

struct SystemAlertLevelTests {
    private let standard = AlertThresholds(
        cpuElevatedPercent: 80,
        cpuCriticalPercent: 95,
        windowSeconds: 10,
        baseIntervalSeconds: 1,
        memoryPressureRule: .warningAndCritical
    )

    private func history(_ value: Double, count: Int = 10) -> [Double] {
        Array(repeating: value, count: count)
    }

    @Test func calmMachineIsNormal() {
        #expect(SystemAlertLevel.level(cpuHistory: history(20), pressure: .normal, thresholds: standard) == .normal)
    }

    @Test func sustainedHighCPUIsElevated() {
        #expect(SystemAlertLevel.level(cpuHistory: history(85), pressure: .normal, thresholds: standard) == .elevated)
    }

    @Test func sustainedSaturatedCPUIsCritical() {
        #expect(SystemAlertLevel.level(cpuHistory: history(97), pressure: nil, thresholds: standard) == .critical)
    }

    @Test func shortSpikeIsIgnored() {
        let spike = history(10, count: 9) + [100]
        #expect(SystemAlertLevel.level(cpuHistory: spike, pressure: .normal, thresholds: standard) == .normal)
    }

    @Test func notEnoughSamplesIsNormal() {
        #expect(SystemAlertLevel.level(cpuHistory: history(99, count: 3), pressure: nil, thresholds: standard) == .normal)
    }

    @Test func memoryPressureRaisesLevel() {
        #expect(SystemAlertLevel.level(cpuHistory: [], pressure: .warning, thresholds: standard) == .elevated)
        #expect(SystemAlertLevel.level(cpuHistory: history(85), pressure: .critical, thresholds: standard) == .critical)
    }

    @Test(arguments: [
        (MemoryPressureRule.ignore, MemoryPressure.critical, SystemAlertLevel.normal),
        (.criticalOnly, .warning, .normal),
        (.criticalOnly, .critical, .critical),
        (.warningAndCritical, .warning, .elevated),
    ])
    func pressureRuleDecidesWhichLevelsCount(rule: MemoryPressureRule, pressure: MemoryPressure, expected: SystemAlertLevel) {
        #expect(SystemAlertLevel.pressureLevel(pressure, rule: rule) == expected)
    }

    @Test func windowIsConvertedToSamples() {
        let thresholds = AlertThresholds(
            cpuElevatedPercent: 80, cpuCriticalPercent: 95, windowSeconds: 30,
            baseIntervalSeconds: 5, memoryPressureRule: .ignore
        )
        #expect(thresholds.cpuWindowSamples == 6)
    }

    @Test func criticalNeverBelowElevated() {
        let thresholds = AlertThresholds(
            cpuElevatedPercent: 90, cpuCriticalPercent: 70, windowSeconds: 10,
            baseIntervalSeconds: 1, memoryPressureRule: .ignore
        )
        #expect(thresholds.cpuCriticalPercent == 90)
    }
}
