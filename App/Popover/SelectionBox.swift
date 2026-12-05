import DevCenterCore
import SwiftUI

struct SelectionBox: View {
    let mark: DiskCleanupSelection.Mark
    let onToggle: () -> Void

    var body: some View {
        Button(action: onToggle) {
            Image(systemName: symbolName)
                .foregroundStyle(mark == .off ? AnyShapeStyle(.secondary) : AnyShapeStyle(.tint))
        }
        .buttonStyle(.borderless)
    }

    private var symbolName: String {
        switch mark {
        case .off:
            return "square"
        case .partial:
            return "minus.square.fill"
        case .on:
            return "checkmark.square.fill"
        }
    }
}
