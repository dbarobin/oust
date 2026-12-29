import AppKit
import SwiftUI

/// Colors by meaning, each with its own value for light and dark mode. Views use nothing else.
enum Theme {
    // MARK: Surfaces

    /// Tint over the window's vibrancy: cool white, or a blue graphite that stays short of black.
    static let canvas = dynamic(light: (0xF3F6FC, 0.80), dark: (0x11141C, 0.84))
    static let card = dynamic(light: (0xFFFFFF, 0.80), dark: (0xC9D8FF, 0.055))
    static let cardHover = dynamic(light: (0x1C2750, 0.045), dark: (0xC9D8FF, 0.055))
    /// Things that lie on top of everything, such as dialogs.
    static let raised = dynamic(light: (0xFFFFFF, 1), dark: (0x1E222D, 1))
    static let control = dynamic(light: (0x1C2750, 0.060), dark: (0xC9D8FF, 0.080))
    static let controlHover = dynamic(light: (0x1C2750, 0.100), dark: (0xC9D8FF, 0.135))
    static let thumb = dynamic(light: (0xFFFFFF, 1), dark: (0xC9D8FF, 0.170))
    /// The empty place an app leaves behind.
    static let socket = dynamic(light: (0xE0E6F2, 1), dark: (0x090B11, 1))
    static let scrim = dynamic(light: (0x1A2036, 0.24), dark: (0x04060C, 0.55))

    // MARK: Edges

    static let hairline = dynamic(light: (0x1C2750, 0.08), dark: (0xD5E1FF, 0.10))
    /// The upper edge catches the light in dark mode.
    static let highlight = dynamic(light: (0xFFFFFF, 0.95), dark: (0xD5E1FF, 0.20))
    static let dash = dynamic(light: (0x1C2750, 0.22), dark: (0xC9D8FF, 0.24))
    static let shadow = dynamic(light: (0x1C2750, 0.09), dark: (0x000000, 0.34))
    static let deepShadow = dynamic(light: (0x1C2750, 0.24), dark: (0x000000, 0.62))

    // MARK: Text

    static let text = dynamic(light: (0x131722, 1), dark: (0xF1F4FB, 1))
    static let textSecondary = dynamic(light: (0x545C70, 1), dark: (0xA3ACC0, 1))
    static let textTertiary = dynamic(light: (0x6C758A, 1), dark: (0x838DA3, 1))

    // MARK: Accent

    /// Electric indigo; it runs into cyan wherever there is room for a gradient.
    static let accent = dynamic(light: (0x4F3FF0, 1), dark: (0x9A8CFF, 1))
    static let ion = dynamic(light: (0x0AA5CC, 1), dark: (0x45E3FF, 1))
    static let accentSoft = dynamic(light: (0x5546F0, 0.08), dark: (0x7C6CFF, 0.15))
    static let glow = dynamic(light: (0x5B6CFF, 0.34), dark: (0x5F7BFF, 0.50))
    static let positive = dynamic(light: (0x0C8A63, 1), dark: (0x4FE3B0, 1))
    /// Filled controls, dark enough for white text in both modes.
    static let fill = LinearGradient(colors: [dynamic(light: (0x6248FF, 1), dark: (0x6B50FF, 1)), dynamic(light: (0x1873E0, 1), dark: (0x1A78E6, 1))],
                                     startPoint: .topLeading, endPoint: .bottomTrailing)
    /// Lines that shine.
    static let beam = LinearGradient(colors: [accent, ion], startPoint: .bottomLeading, endPoint: .topTrailing)

    /// The parts of the size bar. Checked for contrast and color blindness against the card, in this order.
    static func color(_ category: FileCategory) -> Color {
        switch category {
        case .app: dynamic(light: (0x5546F0, 1), dark: (0x7C6CFF, 1))
        case .data: dynamic(light: (0x0891B2, 1), dark: (0x1FA3C4, 1))
        case .caches: dynamic(light: (0xC98500, 1), dark: (0xB9851A, 1))
        case .settings: dynamic(light: (0xB844B0, 1), dark: (0xC35ABB, 1))
        }
    }

    private static func dynamic(light: (Int, Double), dark: (Int, Double)) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let (hex, alpha) = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255, alpha: alpha)
        })
    }
}

/// SF Pro in the few sizes Oust uses.
enum Typeface {
    static let hero = Font.system(size: 25, weight: .semibold).monospacedDigit()
    static let title = Font.system(size: 19, weight: .semibold)
    static let headline = Font.system(size: 14, weight: .semibold)
    static let body = Font.system(size: 13, weight: .medium)
    static let button = Font.system(size: 13, weight: .semibold).monospacedDigit()
    static let caption = Font.system(size: 11.5).monospacedDigit()
    static let number = Font.system(size: 12.5, weight: .medium).monospacedDigit()
}

enum Motion {
    /// The window, which `WindowSpring` moves with the same numbers.
    static let windowResponse = 0.52, windowDamping = 0.82
    static let hover = Animation.spring(response: 0.32, dampingFraction: 0.66)
    static let content = Animation.spring(response: 0.42, dampingFraction: 0.86)
    static let press = Animation.spring(response: 0.20, dampingFraction: 0.70)
    static let exit = Animation.timingCurve(0.5, 0, 0.9, 0.4, duration: 0.34)

    @MainActor static var isReduced: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
}

enum Metrics {
    static let header: CGFloat = 52
    static let cardRadius: CGFloat = 16
    static let zoneRadius: CGFloat = 28
    static let compact = CGSize(width: 440, height: 420)
    static let list = CGSize(width: 540, height: 680)
    static let reviewWidth: CGFloat = 540
}
