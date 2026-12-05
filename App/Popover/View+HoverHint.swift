import SwiftUI

extension View {
    func hoverHint(_ key: LocalizedStringKey, isAccessibilityHint: Bool = true) -> some View {
        modifier(HoverHint(text: Text(key), isAccessibilityHint: isAccessibilityHint))
    }

    func hoverHint(verbatim text: String) -> some View {
        modifier(HoverHint(text: Text(verbatim: text), isAccessibilityHint: false))
    }

    func hoverHintHost() -> some View {
        modifier(HoverHintHost())
    }
}
