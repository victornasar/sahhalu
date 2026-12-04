import AppKit
import SwiftUI

/// Brand images ship as loose files in Contents/Resources (no asset catalog, no actool).
@MainActor
enum Brand {
    /// Template image: macOS tints it for light and dark menu bars.
    static let menuBarIcon: NSImage = {
        let image = loadImage(named: "MenuBarIcon") ?? NSImage(systemSymbolName: "book.closed", accessibilityDescription: "Sahhalu") ?? NSImage()
        image.size = NSSize(width: 18, height: 18)
        image.isTemplate = true
        return image
    }()

    static let markInk: NSImage = loadImage(named: "SahhaluMark-ink") ?? NSImage()
    static let markPaper: NSImage = loadImage(named: "SahhaluMark-paper") ?? NSImage()

    private static func loadImage(named name: String) -> NSImage? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "pdf") else { return nil }
        return NSImage(contentsOf: url)
    }
}

/// The reed-cut mark. Ink on light backgrounds, paper on dark.
struct SahhaluMark: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Image(nsImage: colorScheme == .dark ? Brand.markPaper : Brand.markInk)
            .resizable()
            .scaledToFit()
            .accessibilityLabel("Sahhalu")
    }
}
