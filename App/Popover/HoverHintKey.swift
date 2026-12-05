import SwiftUI

struct HoverHintAnchor {
    let text: Text
    let bounds: Anchor<CGRect>
}

struct HoverHintKey: PreferenceKey {
    static let defaultValue: HoverHintAnchor? = nil

    static func reduce(value: inout HoverHintAnchor?, nextValue: () -> HoverHintAnchor?) {
        value = value ?? nextValue()
    }
}
