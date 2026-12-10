import SahhaluCore
import AppKit
import SwiftUI

/// Ink on paper, at dawn.
/// Paper ground, Midād ink, Graphite secondary, and Fajr reserved strictly for meaningful moments.
enum SahhaluTheme {
    static let paper = adaptiveColor(light: 0xF6F3EC, dark: 0x141416)
    static let paperElevated = adaptiveColor(light: 0xEFECE3, dark: 0x1B1B1E)
    static let midad = adaptiveColor(light: 0x1A1918, dark: 0xEFEAE0)
    static let graphite = adaptiveColor(light: 0x6E6A63, dark: 0x9A958C)
    static let hairline = adaptiveColor(light: 0x1A1918, alpha: 0.10, dark: 0xEFEAE0, darkAlpha: 0.12)
    static let fajr = adaptiveColor(light: 0x3E5A7A, dark: 0x8FA9C8)
    static let fajrTint = adaptiveColor(light: 0x3E5A7A, alpha: 0.10, dark: 0x8FA9C8, darkAlpha: 0.14)

    /// Slow, soft motion (380ms). Never bouncy.
    static let settle = Animation.easeInOut(duration: 0.38)

    /// Dua → next dua: the finished one lifts off quickly, then the next settles in (≈380ms total).
    /// Opacity only — no slide — so it reads as ink, and stays calm under Reduce Motion.
    static var duaSwap: AnyTransition {
        .asymmetric(
            insertion: .opacity.animation(.easeInOut(duration: 0.28).delay(0.10)),
            removal: .opacity.animation(.easeOut(duration: 0.16))
        )
    }

    /// Noto Naskh Arabic (SIL OFL) for Arabic dua text. Bundled and registered at launch.
    static func arabicFont(size: CGFloat) -> Font {
        .custom(BundledFonts.arabicFamily, size: size)
    }

    /// `Text.lineSpacing` for Arabic at `size`, giving roughly 1.9em between lines.
    static func arabicLineSpacing(size: CGFloat) -> CGFloat {
        BundledFonts.arabicLineSpacing(size: size)
    }

    private static func adaptiveColor(
        light: UInt32,
        alpha: CGFloat = 1,
        dark: UInt32,
        darkAlpha: CGFloat = 1
    ) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            return nsColor(hex: isDark ? dark : light, alpha: isDark ? darkAlpha : alpha)
        })
    }

    private static func nsColor(hex: UInt32, alpha: CGFloat) -> NSColor {
        let r = CGFloat((hex >> 16) & 0xFF) / 255
        let g = CGFloat((hex >> 8) & 0xFF) / 255
        let b = CGFloat(hex & 0xFF) / 255
        return NSColor(srgbRed: r, green: g, blue: b, alpha: alpha)
    }
}
