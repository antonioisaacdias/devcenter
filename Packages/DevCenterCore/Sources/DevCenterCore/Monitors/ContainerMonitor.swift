import Observation
import os

/// Containers of one Colima profile.
public struct ProfileContainers: Sendable, Equatable, Identifiable {
    public var id: String { profile.id }
    public let profile: ColimaProfile
    public let containers: [Container]
    /// Set when the last refresh failed; `containers` then holds the last known list.
    public let refreshError: ContainerRuntimeError?

    init(profile: ColimaProfile, containers: [Container], refreshError: ContainerRuntimeError?) {
        self.profile = profile
        self.containers = containers
        self.refreshError = refreshError
    }
}

public enum ContainersState: Sendable, Equatable {
    case loading
    case colimaNotInstalled
    /// Listing profiles failed and there is no earlier list to show.
    case unavailable(ContainerRuntimeError)
    case loaded([ProfileContainers])
}

/// Progress of a user action on a container or a profile.
public enum ActionState<Action: Sendable & Equatable>: Sendable, Equatable {
    case running(Action)
    case failed(ContainerRuntimeError)
}

/// Observable container state for the UI. Polls only while the popover is visible.
@Observable
@MainActor
public final class ContainerMonitor {
    public private(set) var state: ContainersState = .loading
    public private(set) var usageByContainerID: [Container.ID: ContainerUsage] = [:]
    public private(set) var actionStates: [Container.ID: ActionState<ContainerAction>] = [:]
    public private(set) var profileActionStates: [ColimaProfile.ID: ActionState<ProfileAction>] = [:]

    private let runtime: any ContainerRuntime
    @ObservationIgnored private var plan: PollingPlan
    @ObservationIgnored private var isPollingEnabled = false
    @ObservationIgnored private var previousCPUByContainerID: [Container.ID: ContainerCPUCounters] = [:]
    @ObservationIgnored private var listTask: Task<Void, Never>?
    @ObservationIgnored private var statsTask: Task<Void, Never>?

    public init(runtime: any ContainerRuntime, plan: PollingPlan) {
        self.runtime = runtime
        self.plan = plan
    }

    public func setPolling(_ isEnabled: Bool) {
        isPollingEnabled = isEnabled
        if isEnabled {
            startTasks()
        } else {
            stopTasks()
        }
    }

    public func setPollingPlan(_ newPlan: PollingPlan) {
        guard newPlan != plan else {
            return
        }
        plan = newPlan
        if isPollingEnabled {
            stopTasks()
            startTasks()
        }
    }

    /// Starts `action` in the background; progress and errors appear in `actionStates`.
    public func perform(_ action: ContainerAction, on container: Container, in profile: ColimaProfile) {
        Task {
            await performAndRefresh(action, on: container, in: profile)
        }
    }

    /// Starts or stops a Colima VM in the background; progress appears in `profileActionStates`.
    public func perform(_ action: ProfileAction, on profile: ColimaProfile) {
        Task {
            await performAndRefresh(action, on: profile)
        }
    }

    /// Whether the list and stats loops are running. Exposed for tests.
    var hasPollingTasks: Bool {
        listTask != nil && statsTask != nil
    }

    func performAndRefresh(_ action: ContainerAction, on container: Container, in profile: ColimaProfile) async {
        actionStates[container.id] = .running(action)
        do {
            try await runtime.perform(action, on: container, in: profile)
            actionStates[container.id] = nil
        } catch {
            Log.containers.error(
                "\(action.rawValue, privacy: .public) \(container.name, privacy: .public) failed: \(String(describing: error), privacy: .public)"
            )
            actionStates[container.id] = .failed(error)
        }
        await refreshContainers()
    }

    func performAndRefresh(_ action: ProfileAction, on profile: ColimaProfile) async {
        profileActionStates[profile.id] = .running(action)
        do {
            try await runtime.perform(action, on: profile)
            profileActionStates[profile.id] = nil
        } catch {
            Log.containers.error(
                "\(action.rawValue, privacy: .public) profile \(profile.name, privacy: .public) failed: \(String(describing: error), privacy: .public)"
            )
            profileActionStates[profile.id] = .failed(error)
        }
        await refreshContainers()
    }

    func refreshContainers() async {
        let profiles: [ColimaProfile]
        do {
            profiles = try await runtime.listProfiles()
        } catch .colimaNotInstalled {
            state = .colimaNotInstalled
            return
        } catch {
            Log.containers.debug("Listing profiles failed: \(String(describing: error), privacy: .public)")
            markProfilesFailed(with: error)
            return
        }
        var groups: [ProfileContainers] = []
        for profile in profiles where profile.usesDocker {
            groups.append(await loadContainers(of: profile))
        }
        state = .loaded(groups)
        forgetVanishedContainers(keeping: groups)
    }

    func refreshStats() async {
        let targets = runningContainers()
        guard !targets.isEmpty else {
            return
        }
        let runtime = self.runtime
        let results = await withTaskGroup(of: (Container.ID, ContainerStats?).self) { group in
            for (container, profile) in targets {
                group.addTask {
                    let stats = try? await runtime.stats(for: container, in: profile)
                    return (container.id, stats)
                }
            }
            var collected: [(Container.ID, ContainerStats?)] = []
            for await result in group {
                collected.append(result)
            }
            return collected
        }
        for (containerID, stats) in results {
            applyStats(stats, to: containerID)
        }
    }

    private func loadContainers(of profile: ColimaProfile) async -> ProfileContainers {
        guard profile.isRunning else {
            return ProfileContainers(profile: profile, containers: [], refreshError: nil)
        }
        do {
            let containers = try await runtime.listContainers(in: profile)
            return ProfileContainers(profile: profile, containers: containers, refreshError: nil)
        } catch {
            Log.containers.debug(
                "Listing containers of \(profile.name, privacy: .public) failed: \(String(describing: error), privacy: .public)"
            )
            let lastKnown = lastKnownContainers(of: profile)
            return ProfileContainers(profile: profile, containers: lastKnown, refreshError: error)
        }
    }

    private func applyStats(_ stats: ContainerStats?, to containerID: Container.ID) {
        guard let stats else {
            usageByContainerID[containerID] = nil
            return
        }
        let previous = previousCPUByContainerID[containerID]
        usageByContainerID[containerID] = ContainerUsage(stats: stats, previousCPU: previous)
        previousCPUByContainerID[containerID] = stats.cpu
    }

    private func markProfilesFailed(with error: ContainerRuntimeError) {
        guard case .loaded(let groups) = state, !groups.isEmpty else {
            state = .unavailable(error)
            return
        }
        state = .loaded(
            groups.map { ProfileContainers(profile: $0.profile, containers: $0.containers, refreshError: error) })
    }

    private func lastKnownContainers(of profile: ColimaProfile) -> [Container] {
        guard case .loaded(let groups) = state else {
            return []
        }
        return groups.first { $0.profile.name == profile.name }?.containers ?? []
    }

    private func runningContainers() -> [(Container, ColimaProfile)] {
        guard case .loaded(let groups) = state else {
            return []
        }
        return groups.flatMap { group in
            group.containers
                .filter { $0.state == .running }
                .map { ($0, group.profile) }
        }
    }

    /// Drops cached counters, usage and action errors of containers that no longer exist.
    private func forgetVanishedContainers(keeping groups: [ProfileContainers]) {
        let liveIDs = Set(groups.flatMap { $0.containers.map(\.id) })
        previousCPUByContainerID = previousCPUByContainerID.filter { liveIDs.contains($0.key) }
        usageByContainerID = usageByContainerID.filter { liveIDs.contains($0.key) }
        actionStates = actionStates.filter { liveIDs.contains($0.key) }
    }

    private func startTasks() {
        if listTask == nil {
            listTask = repeatingTask(every: plan.containerList) { [weak self] in
                guard let self else {
                    return false
                }
                await self.refreshContainers()
                return true
            }
        }
        if statsTask == nil {
            statsTask = repeatingTask(every: plan.containerStats) { [weak self] in
                guard let self else {
                    return false
                }
                await self.refreshStats()
                return true
            }
        }
    }

    private func stopTasks() {
        listTask?.cancel()
        listTask = nil
        statsTask?.cancel()
        statsTask = nil
    }
}
