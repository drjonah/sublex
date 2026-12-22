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
    static let secondary = Color.gray

    static let margin: CGFloat = 24
    static let compactMargin: CGFloat = 20
    static let cardRadius: CGFloat = 14
    static let controlRadius: CGFloat = 18
    static let rowHeight: CGFloat = 48
    static let hairlineWidth: CGFloat = 0.5
    static let hairline = Color.gray.opacity(0.28)

    static func word(_ size: CGFloat) -> Font {
        .system(size: size, weight: .regular, design: .serif)
    }

    static func title(_ size: CGFloat) -> Font {
        .system(size: size, weight: .regular, design: .serif)
    }

    static func body(_ size: CGFloat) -> Font {
        .system(size: size, weight: .regular, design: .default)
    }

    static func label(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .default)
    }

    static func serif(_ size: CGFloat, italic: Bool = false) -> Font {
        let font = word(size)
        return italic ? font.italic() : font
    }

    static func sans(_ size: CGFloat) -> Font { body(size) }
}

typealias Theme = SublexTheme
