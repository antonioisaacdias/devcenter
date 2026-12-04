import SwiftUI

/// Small filled circle used for state and legend markers.
struct StatusDot: View {
    private static let diameter: CGFloat = 6

    let color: Color

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: Self.diameter, height: Self.diameter)
    }
}
