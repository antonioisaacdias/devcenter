import DevCenterCore
import SwiftUI

struct ProfileHeader: View {
    let profile: ColimaProfile

    var body: some View {
        HStack {
            StatusDot(color: profile.isRunning ? .green : .secondary)
            Text(profile.name)
                .font(.subheadline.bold())
            Spacer()
            if profile.isRunning {
                Text("\(profile.cpuCount) CPU · \(MetricFormat.bytes(profile.memoryBytes))")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            } else {
                Text("Stopped")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
