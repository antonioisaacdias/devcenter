import Testing

@testable import DevCenterCore

struct PollingPlanTests {
    @Test(arguments: PollingPlan.allowedBaseSeconds)
    func tiersScaleWithBase(baseSeconds: Int) {
        let plan = PollingPlan(baseSeconds: baseSeconds)
        #expect(plan.liveMetrics == .seconds(baseSeconds))
        #expect(plan.topProcesses == .seconds(baseSeconds * 2))
        #expect(plan.containerList == .seconds(baseSeconds * 3))
        #expect(plan.containerStats == .seconds(baseSeconds * 5))
        #expect(plan.systemInfo == .seconds(baseSeconds * 10))
    }

    @Test(arguments: [0, -3, 7])
    func unsupportedBaseFallsBackToDefault(baseSeconds: Int) {
        #expect(PollingPlan(baseSeconds: baseSeconds).baseInterval == .seconds(PollingPlan.defaultBaseSeconds))
    }
}
