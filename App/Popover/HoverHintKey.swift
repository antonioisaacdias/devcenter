import SwiftUI

struct HoverHintKey: PreferenceKey {
    static let defaultValue: HoverHintAnchor? = nil

    static func reduce(value: inout HoverHintAnchor?, nextValue: () -> HoverHintAnchor?) {
        value = value ?? nextValue()
    }
}
