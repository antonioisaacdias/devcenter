import SwiftUI

private struct HoverHint: ViewModifier {
    private static let delay: Duration = .milliseconds(500)

    let text: Text
    @State private var isHovering = false
    @State private var isShowing = false

    func body(content: Content) -> some View {
        content
            .contentShape(Rectangle())
            .onHover { hovering in
                isHovering = hovering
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
            .accessibilityHint(text)
    }
}

private struct HoverHintAnchor {
    let text: Text
    let bounds: Anchor<CGRect>
}

private struct HoverHintKey: PreferenceKey {
    static let defaultValue: HoverHintAnchor? = nil

    static func reduce(value: inout HoverHintAnchor?, nextValue: () -> HoverHintAnchor?) {
        value = value ?? nextValue()
    }
}

private struct HoverHintHost: ViewModifier {
    private static let gap: CGFloat = 4
    private static let margin: CGFloat = 6
    private static let cornerRadius: CGFloat = 5

    func body(content: Content) -> some View {
        content.overlayPreferenceValue(HoverHintKey.self) { hint in
            GeometryReader { proxy in
                if let hint {
                    bubble(hint.text, around: proxy[hint.bounds], in: proxy.size)
                }
            }
        }
    }

    private func bubble(_ text: Text, around rect: CGRect, in size: CGSize) -> some View {
        text
            .font(.caption)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: Self.cornerRadius))
            .overlay(RoundedRectangle(cornerRadius: Self.cornerRadius).strokeBorder(.separator))
            .fixedSize()
            .alignmentGuide(.leading) { dimensions in
                let centered = rect.midX - dimensions.width / 2
                let maxX = size.width - dimensions.width - Self.margin
                return -min(max(centered, Self.margin), maxX)
            }
            .alignmentGuide(.top) { dimensions in
                let below = rect.maxY + Self.gap
                if below + dimensions.height <= size.height {
                    return -below
                }
                return -(rect.minY - Self.gap - dimensions.height)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .allowsHitTesting(false)
    }
}

extension View {
    func hoverHint(_ key: LocalizedStringKey) -> some View {
        modifier(HoverHint(text: Text(key)))
    }

    func hoverHint(verbatim text: String) -> some View {
        modifier(HoverHint(text: Text(verbatim: text)))
    }

    func hoverHintHost() -> some View {
        modifier(HoverHintHost())
    }
}
