import AppKit
import DevCenterCore
import SwiftUI

/// Owl in the menu bar. Template (follows the menu bar color) when all is well; orange or red
/// when `SystemAlertLevel` says the machine is under sustained load or memory pressure.
struct MenuBarIcon: View {
    private static let imageName = "MenuBarOwl"

    let level: SystemAlertLevel

    var body: some View {
        Image(nsImage: image)
            .accessibilityLabel("DevCenter")
    }

    private var image: NSImage {
        guard let owl = NSImage(named: Self.imageName) else {
            return NSImage()
        }
        guard let color = tint else {
            owl.isTemplate = true
            return owl
        }
        return Self.tinted(owl, with: color)
    }

    private var tint: NSColor? {
        switch level {
        case .normal:
            return nil
        case .elevated:
            return .systemOrange
        case .critical:
            return .systemRed
        }
    }

    /// Paints the template's opaque pixels with `color`. The result is not a template,
    /// so the menu bar keeps the color instead of turning it black or white.
    private static func tinted(_ template: NSImage, with color: NSColor) -> NSImage {
        let image = NSImage(size: template.size, flipped: false) { rect in
            template.draw(in: rect)
            color.set()
            rect.fill(using: .sourceAtop)
            return true
        }
        image.isTemplate = false
        return image
    }
}
