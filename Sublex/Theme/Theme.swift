import SwiftUI

enum AppearanceMode: String, CaseIterable, Identifiable {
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
}

/// Strict monochrome type and spacing. New York is reserved for words and screen titles.
enum SublexTheme {
    static let background = Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? .black : .white })
    static let foreground = Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? .white : .black })
    /// The switch knob is always white, so a white track would hide it in dark mode.
    static let switchTint = Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? .systemGray : .black })
    static let margin: CGFloat = 24

    static func word(_ size: CGFloat) -> Font {
        .system(size: size, design: .serif)
    }
}
