import DevCenterCore
import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    private static let cpuPercentStep = 5
    private static let cpuPercentFloor = 50

    @AppStorage(SettingsKeys.pollingBaseSeconds) private var pollingBaseSeconds = PollingPlan.defaultBaseSeconds
    @AppStorage(SettingsKeys.alertCPUElevatedPercent) private var alertCPUElevatedPercent = AlertThresholds
        .defaultCPUElevatedPercent
    @AppStorage(SettingsKeys.alertCPUCriticalPercent) private var alertCPUCriticalPercent = AlertThresholds
        .defaultCPUCriticalPercent
    @AppStorage(SettingsKeys.alertWindowSeconds) private var alertWindowSeconds = AlertThresholds.defaultWindowSeconds
    @AppStorage(SettingsKeys.alertMemoryPressureRule) private var alertMemoryPressureRule = AlertThresholds
        .defaultMemoryPressureRule
    @AppStorage(SettingsKeys.diskCleanupProjectFolders) private var projectFolders = StoredSettings
        .defaultProjectFolders
    @AppStorage(SettingsKeys.diskCleanupIncludesNodeModules) private var includesNodeModules = false
    @State private var isChoosingProjectFolder = false
    @State private var isLaunchAtLoginEnabled = LaunchAtLogin.isEnabled
    @State private var language = AppLanguage.current
    @State private var needsRelaunch = false

    var body: some View {
        Form {
            Section("General") {
                Toggle("Launch at login", isOn: launchAtLoginBinding)

                Picker("Polling interval", selection: $pollingBaseSeconds) {
                    ForEach(PollingPlan.allowedBaseSeconds, id: \.self) { seconds in
                        Text("\(seconds) s").tag(seconds)
                    }
                }

                languagePicker
            }

            Section {
                Stepper(value: $alertCPUElevatedPercent, in: elevatedRange, step: Self.cpuPercentStep) {
                    LabeledContent(
                        "Orange when CPU reaches", value: MetricFormat.percent(Double(alertCPUElevatedPercent)))
                }
                Stepper(value: $alertCPUCriticalPercent, in: criticalRange, step: Self.cpuPercentStep) {
                    LabeledContent("Red when CPU reaches", value: MetricFormat.percent(Double(alertCPUCriticalPercent)))
                }
                Picker("CPU average over", selection: $alertWindowSeconds) {
                    ForEach(AlertThresholds.allowedWindowSeconds, id: \.self) { seconds in
                        Text("\(seconds) s").tag(seconds)
                    }
                }
                Picker("Memory pressure", selection: $alertMemoryPressureRule) {
                    ForEach(MemoryPressureRule.allCases, id: \.self) { rule in
                        Text(rule.title).tag(rule)
                    }
                }
            } header: {
                Text("Menu bar icon")
            } footer: {
                Text(
                    "The owl turns orange or red when the CPU average stays above these limits, or when memory pressure rises."
                )
                .foregroundStyle(.secondary)
            }

            diskCleanupSection
        }
        .formStyle(.grouped)
        .frame(width: 440)
        .fixedSize(horizontal: false, vertical: true)
    }

    /// The toggle shows what `SMAppService` reports. Writing it only in this setter (no
    /// `onChange`) keeps a refused or pending registration from triggering an unregister.
    private var launchAtLoginBinding: Binding<Bool> {
        Binding {
            isLaunchAtLoginEnabled
        } set: { isEnabled in
            LaunchAtLogin.setEnabled(isEnabled)
            isLaunchAtLoginEnabled = LaunchAtLogin.isEnabled
        }
    }

    /// Bounds stay valid even if stored values were edited by hand (a reversed range traps).
    private var elevatedRange: ClosedRange<Int> {
        let upper = min(max(alertCPUCriticalPercent, Self.cpuPercentFloor), AlertThresholds.maximumCPUPercent)
        return Self.cpuPercentFloor...upper
    }

    private var criticalRange: ClosedRange<Int> {
        let lower = min(max(alertCPUElevatedPercent, Self.cpuPercentFloor), AlertThresholds.maximumCPUPercent)
        return lower...AlertThresholds.maximumCPUPercent
    }

    private var projectFolderPaths: [String] {
        StoredSettings.projectFolderPaths(from: projectFolders)
    }

    private var diskCleanupSection: some View {
        Section {
            ForEach(projectFolderPaths, id: \.self) { path in
                HStack {
                    Text(verbatim: (path as NSString).abbreviatingWithTildeInPath)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer()
                    Button {
                        removeProjectFolder(path)
                    } label: {
                        Image(systemName: "minus.circle")
                    }
                    .buttonStyle(.borderless)
                    .help("Remove")
                }
            }
            Button("Add folder…") {
                isChoosingProjectFolder = true
            }
            .fileImporter(
                isPresented: $isChoosingProjectFolder,
                allowedContentTypes: [.folder],
                allowsMultipleSelection: true
            ) { result in
                if case .success(let urls) = result {
                    addProjectFolders(urls)
                }
            }
            Toggle("Include node_modules", isOn: $includesNodeModules)
        } header: {
            Text("Disk cleanup")
        } footer: {
            Text(
                "Build caches (.angular, .next, Maven target) are searched in these folders. node_modules comes back only after npm install."
            )
            .foregroundStyle(.secondary)
        }
    }

    private func addProjectFolders(_ urls: [URL]) {
        var paths = projectFolderPaths
        for path in urls.map(\.path) where !paths.contains(path) {
            paths.append(path)
        }
        projectFolders = StoredSettings.storedProjectFolders(paths)
    }

    private func removeProjectFolder(_ path: String) {
        projectFolders = StoredSettings.storedProjectFolders(projectFolderPaths.filter { $0 != path })
    }

    @ViewBuilder
    private var languagePicker: some View {
        Picker("Language", selection: $language) {
            Text("System").tag(AppLanguage.system)
            Text(verbatim: "English").tag(AppLanguage.english)
            Text(verbatim: "Português (Brasil)").tag(AppLanguage.portugueseBrazil)
        }
        .onChange(of: language) { _, newLanguage in
            newLanguage.apply()
            needsRelaunch = true
        }

        if needsRelaunch {
            HStack {
                Text("Relaunch to apply the language.")
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Relaunch") {
                    AppLanguage.relaunch()
                }
            }
        }
    }
}

extension MemoryPressureRule {
    fileprivate var title: LocalizedStringKey {
        switch self {
        case .ignore:
            return "Ignore"
        case .criticalOnly:
            return "Red when critical"
        case .warningAndCritical:
            return "Orange on warning, red when critical"
        }
    }
}
