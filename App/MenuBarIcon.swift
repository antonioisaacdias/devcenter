import AppKit
import DevCenterCore
import SwiftUI

/// Owl in the menu bar. Template (follows the menu bar color) when all is well; orange or red
/// when `SystemAlertLevel` says the machine is under sustained load or memory pressure.
struct MenuBarIcon: View {
    let level: SystemAlertLevel

    var body: some View {
        Image(nsImage: MenuBarImages.image(for: level))
            .accessibilityLabel("DevCenter")
    }
}

/// Builds each icon variant once; the label only swaps between them.
@MainActor
private enum MenuBarImages {
    private static let imageName = "MenuBarOwl"
    /// Used if the asset is ever missing, so the status item never becomes invisible
    /// (the app has no Dock icon to reach it otherwise).
    private static let fallbackSymbolName = "gauge.with.dots.needle.33percent"

    private static let template: NSImage = {
        let owl =
            NSImage(named: imageName)
            ?? NSImage(systemSymbolName: fallbackSymbolName, accessibilityDescription: "DevCenter")
            ?? NSImage()
        owl.isTemplate = true
        return owl
    }()
    private static let elevated = tinted(with: .systemOrange)
    private static let critical = tinted(with: .systemRed)

    static func image(for level: SystemAlertLevel) -> NSImage {
        switch level {
        case .normal:
            return template
        case .elevated:
            return elevated
        case .critical:
            return critical
        }
    }

    /// Paints the template's opaque pixels with `color`. The result is not a template,
    /// so the menu bar keeps the color instead of turning it black or white.
    private static func tinted(with color: NSColor) -> NSImage {
        let source = template
        let image = NSImage(size: source.size, flipped: false) { rect in
            source.draw(in: rect)
            color.set()
            rect.fill(using: .sourceAtop)
            return true
        }
        image.isTemplate = false
        return image
    }
}
