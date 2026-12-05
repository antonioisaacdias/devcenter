import SwiftUI

struct HoverHint: ViewModifier {
    private static let delay: Duration = .milliseconds(500)

    let text: Text
    let isAccessibilityHint: Bool
    @Environment(\.isHoverHintEnabled) private var isEnabled
    @State private var isHovering = false
    @State private var isShowing = false

    func body(content: Content) -> some View {
        content
            .contentShape(Rectangle())
            .onHover { hovering in
                isHovering = hovering && isEnabled
            }
            .onChange(of: isEnabled) { _, enabled in
                if !enabled {
                    isHovering = false
                    isShowing = false
                }
            }
            .task(id: isHovering) {
                guard isHovering else {
                    isShowing = false
                    return
                }
                try? await Task.sleep(for: Self.delay)
                if !Task.isCancelled {
                    isShowing = true
                }
            }
            .anchorPreference(key: HoverHintKey.self, value: .bounds) { bounds in
                isShowing ? HoverHintAnchor(text: text, bounds: bounds) : nil
            }
            .accessibilityHint(isAccessibilityHint ? text : Text(verbatim: ""))
    }
}
