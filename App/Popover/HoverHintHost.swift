import SwiftUI

struct HoverHintHost: ViewModifier {
    private static let gap: CGFloat = 4
    private static let margin: CGFloat = 6
    private static let cornerRadius: CGFloat = 5
    private static let horizontalPadding: CGFloat = 6
    private static let verticalPadding: CGFloat = 3

    func body(content: Content) -> some View {
        content.overlayPreferenceValue(HoverHintKey.self) { hint in
            GeometryReader { proxy in
                if let hint {
                    let rect = proxy[hint.bounds]
                    if rect.intersects(CGRect(origin: .zero, size: proxy.size)) {
                        bubble(hint.text, around: rect, in: proxy.size)
                    }
                }
            }
        }
    }

    private func bubble(_ text: Text, around rect: CGRect, in size: CGSize) -> some View {
        text
            .font(.caption)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, Self.horizontalPadding)
            .padding(.vertical, Self.verticalPadding)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: Self.cornerRadius))
            .overlay(RoundedRectangle(cornerRadius: Self.cornerRadius).strokeBorder(.separator))
            .frame(maxWidth: max(size.width - 2 * Self.margin, 0))
            .fixedSize(horizontal: false, vertical: true)
            .alignmentGuide(.leading) { dimensions in
                let centered = rect.midX - dimensions.width / 2
                let maxX = size.width - dimensions.width - Self.margin
                return -max(min(centered, maxX), Self.margin)
            }
            .alignmentGuide(.top) { dimensions in
                -Self.top(of: dimensions.height, around: rect, in: size)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .allowsHitTesting(false)
    }

    private static func top(of height: CGFloat, around rect: CGRect, in size: CGSize) -> CGFloat {
        let below = rect.maxY + gap
        let above = rect.minY - gap - height
        let preferred = below + height <= size.height ? below : above
        return max(min(preferred, size.height - height - margin), margin)
    }
}
