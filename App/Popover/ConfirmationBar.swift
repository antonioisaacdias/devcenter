import SwiftUI

/// Inline "Are you sure?" line for destructive actions. Inline instead of an alert because an
/// alert would take key focus from the popover window, which the app reads as "popover closed".
struct ConfirmationBar: View {
    let message: LocalizedStringKey
    let confirmTitle: LocalizedStringKey
    let onConfirm: () -> Void
    let onCancel: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Text(message)
                .font(.caption)
                .lineLimit(2)
            Spacer()
            Button("Cancel", action: onCancel)
                .controlSize(.small)
            Button(confirmTitle, role: .destructive, action: onConfirm)
                .controlSize(.small)
        }
    }
}
