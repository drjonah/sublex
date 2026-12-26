import SwiftUI

enum AppearanceMode: String, Codable, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    static let storageKey = "appearance"

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    func isDark(system: Bool) -> Bool {
        switch self {
        case .system: return system
        case .light: return false
        case .dark: return true
        }
    }
}

/// The colors for one look. Compiled into both the app and `SublexWidgetExtension`.
struct Palette {
    let isDark: Bool
    let background, foreground, secondary: Color
    let accent, onAccent: Color
    /// The switch knob is always white, so its track needs a color of its own.
    let track: Color
    /// Settings pages, and the rows and flashcards on top of them.
    let grouped, card, line: Color
    /// Chips on the plain background.
    let raised: Color
}

enum ColorTheme: String, Codable, CaseIterable, Identifiable {
    case mono, paper, midnight, moss, rose, marigold
    var id: String { rawValue }
    var title: String { rawValue.capitalized }

    /// The matching icon in `Assets.xcassets`. Mono is the primary icon, which iOS restores with `nil`.
    /// Never pass "AppIcon": on iOS 26.1 that blocks every later change until the iPhone restarts.
    var iconName: String? { self == .mono ? nil : "AppIcon-\(title)" }

    /// Midnight's light look is dark too, so system controls and the status bar must be light on it.
    var isAlwaysDark: Bool { self == .midnight }

    func colorScheme(for appearance: AppearanceMode) -> ColorScheme? {
        isAlwaysDark ? .dark : appearance.colorScheme
    }

    func palette(dark: Bool) -> Palette { dark ? darkPalette : lightPalette }

    private var lightPalette: Palette {
        switch self {
        case .mono:
            Palette(isDark: false, background: .hex(0xFFFFFF), foreground: .hex(0x000000), secondary: .hex(0x6A6A70),
                    accent: .hex(0x000000), onAccent: .hex(0xFFFFFF), track: .hex(0x000000),
                    grouped: .hex(0xF2F2F7), card: .hex(0xFFFFFF), line: .hex(0xC6C6C8), raised: .hex(0xF2F2F7))
        case .paper:
            Palette(isDark: false, background: .hex(0xF6EFE0), foreground: .hex(0x2E2318), secondary: .hex(0x6C5B47),
                    accent: .hex(0x77421E), onAccent: .hex(0xFFF8EA), track: .hex(0x77421E),
                    grouped: .hex(0xEDE3CF), card: .hex(0xFBF6EB), line: .hex(0xE2D6BF), raised: .hex(0xE8DCC5))
        case .midnight:
            Palette(isDark: false, background: .hex(0x14285C), foreground: .hex(0xF1F5FF), secondary: .hex(0xA9B9E4),
                    accent: .hex(0xBFD0FF), onAccent: .hex(0x0E1D47), track: .hex(0x5B82E0),
                    grouped: .hex(0x0F2050), card: .hex(0x1E3570), line: .hex(0x324A8A), raised: .hex(0x2C4583))
        case .moss:
            Palette(isDark: false, background: .hex(0xEDF2E5), foreground: .hex(0x1C2B19), secondary: .hex(0x53624D),
                    accent: .hex(0x2F5A2C), onAccent: .hex(0xFFFFFF), track: .hex(0x2F5A2C),
                    grouped: .hex(0xE0E8D5), card: .hex(0xF7FAF2), line: .hex(0xD2DDC5), raised: .hex(0xD6E1C9))
        case .rose:
            Palette(isDark: false, background: .hex(0xFCEDEF), foreground: .hex(0x47142A), secondary: .hex(0x805063),
                    accent: .hex(0xA12650), onAccent: .hex(0xFFFFFF), track: .hex(0xA12650),
                    grouped: .hex(0xF6DFE3), card: .hex(0xFFF8F9), line: .hex(0xEECFD6), raised: .hex(0xF3D5DB))
        case .marigold:
            Palette(isDark: false, background: .hex(0xF9CB40), foreground: .hex(0x211A00), secondary: .hex(0x564300),
                    accent: .hex(0x211A00), onAccent: .hex(0xF9CB40), track: .hex(0x211A00),
                    grouped: .hex(0xF1BD27), card: .hex(0xFBD972), line: .hex(0xE3B233), raised: .hex(0xEDB92B))
        }
    }

    private var darkPalette: Palette {
        switch self {
        case .mono:
            Palette(isDark: true, background: .hex(0x000000), foreground: .hex(0xFFFFFF), secondary: .hex(0x98989F),
                    accent: .hex(0xFFFFFF), onAccent: .hex(0x000000), track: .hex(0x8E8E93),
                    grouped: .hex(0x000000), card: .hex(0x1C1C1E), line: .hex(0x38383A), raised: .hex(0x1C1C1E))
        case .paper:
            Palette(isDark: true, background: .hex(0x1B1610), foreground: .hex(0xF1E5D1), secondary: .hex(0xAD9B82),
                    accent: .hex(0xE3B684), onAccent: .hex(0x2A1A0B), track: .hex(0xA8763F),
                    grouped: .hex(0x15110C), card: .hex(0x28211A), line: .hex(0x3D3328), raised: .hex(0x3A3025))
        case .midnight:
            Palette(isDark: true, background: .hex(0x080F26), foreground: .hex(0xE3EAFC), secondary: .hex(0x8D9DC9),
                    accent: .hex(0x9CB6F8), onAccent: .hex(0x0A1638), track: .hex(0x4F74CF),
                    grouped: .hex(0x060B1C), card: .hex(0x141F40), line: .hex(0x28355D), raised: .hex(0x233057))
        case .moss:
            Palette(isDark: true, background: .hex(0x10180F), foreground: .hex(0xE1EBD8), secondary: .hex(0x93A58A),
                    accent: .hex(0xA9CE93), onAccent: .hex(0x13240F), track: .hex(0x5F8A52),
                    grouped: .hex(0x0B110A), card: .hex(0x1B261A), line: .hex(0x303E2D), raised: .hex(0x2B3928))
        case .rose:
            Palette(isDark: true, background: .hex(0x1F0E15), foreground: .hex(0xFBDDE4), secondary: .hex(0xC08E9E),
                    accent: .hex(0xF49AB2), onAccent: .hex(0x3A0A1C), track: .hex(0xC2557A),
                    grouped: .hex(0x170A10), card: .hex(0x2E1720), line: .hex(0x4A2935), raised: .hex(0x432430))
        case .marigold:
            Palette(isDark: true, background: .hex(0x17130A), foreground: .hex(0xFAD264), secondary: .hex(0xB79D55),
                    accent: .hex(0xF9CB40), onAccent: .hex(0x211A00), track: .hex(0x9A7415),
                    grouped: .hex(0x100D06), card: .hex(0x262010), line: .hex(0x40371D), raised: .hex(0x3A3119))
        }
    }
}

private extension Color {
    static func hex(_ value: UInt32) -> Color {
        Color(.sRGB, red: Double(value >> 16 & 0xFF) / 255, green: Double(value >> 8 & 0xFF) / 255,
              blue: Double(value & 0xFF) / 255)
    }
}
