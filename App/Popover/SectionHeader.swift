import SwiftUI

/// Title on the left, main value on the right.
struct SectionHeader: View {
    let title: LocalizedStringKey
    let value: String

    var body: some View {
        HStack {
            Text(title)
                .font(.headline)
            Spacer()
            Text(value)
                .font(.headline.monospacedDigit())
        }
    }
}
