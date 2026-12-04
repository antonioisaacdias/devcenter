/// Polling intervals for every data tier, all derived from one base interval.
public struct PollingPlan: Sendable, Equatable {
    public static let allowedBaseSeconds = [1, 2, 5]
    public static let defaultBaseSeconds = 1

    public let baseInterval: Duration

    public init(baseInterval: Duration) {
        self.baseInterval = baseInterval
    }

    public init(baseSeconds: Int) {
        self.init(baseInterval: .seconds(baseSeconds))
    }

    public var liveMetrics: Duration { baseInterval }
    public var topProcesses: Duration { baseInterval * 2 }
    public var containerList: Duration { baseInterval * 3 }
    public var containerStats: Duration { baseInterval * 5 }
    public var systemInfo: Duration { baseInterval * 10 }
}

/// Runs `operation`, sleeps `interval`, and repeats until the task is cancelled.
/// It never overlaps itself because it waits for `operation` before sleeping.
@MainActor
func repeatingTask(every interval: Duration, operation: @escaping @MainActor () async -> Void) -> Task<Void, Never> {
    Task { @MainActor in
        while !Task.isCancelled {
            await operation()
            // Tolerance lets macOS coalesce wake-ups, which saves energy.
            try? await Task.sleep(for: interval, tolerance: interval / 10)
        }
    }
}
