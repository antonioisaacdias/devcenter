import AppKit
import SwiftUI

struct FooterBar: View {
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        HStack {
            Button("Settings…") {
                // An accessory (LSUIElement) app must activate itself or Settings opens behind other windows.
                NSApp.activate()
                openSettings()
            }
            Spacer()
            Button("Quit DevCenter") {
                NSApp.terminate(nil)
            }
        }
        .buttonStyle(.borderless)
    }
}
