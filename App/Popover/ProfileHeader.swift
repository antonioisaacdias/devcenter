import DevCenterCore
import SwiftUI

struct ProfileHeader: View {
    let profile: ColimaProfile

    var body: some View {
        HStack {
            Circle()
                .fill(profile.isRunning ? Color.green : Color.secondary)
                .frame(width: 6, height: 6)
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
