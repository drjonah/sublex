import SwiftUI

/// Shared type and spacing. New York is reserved for words and screen titles.
enum SublexTheme {
    static let margin: CGFloat = 24

    static func word(_ size: CGFloat) -> Font {
        .system(size: size, design: .serif)
    }
}

private struct PaletteKey: EnvironmentKey {
    static let defaultValue = ColorTheme.mono.palette(dark: false)
}

extension EnvironmentValues {
    var palette: Palette {
        get { self[PaletteKey.self] }
        set { self[PaletteKey.self] = newValue }
    }
}

extension View {
    /// Sets the text, control and background colors for everything inside.
    func themed(_ palette: Palette) -> some View {
        foregroundStyle(palette.foreground, palette.secondary)
            .tint(palette.accent)
            .environment(\.palette, palette)
    }

    /// Replaces the system background of a `Form` or `List`.
    func listBackground(_ color: Color) -> some View {
        scrollContentBackground(.hidden).background(color.ignoresSafeArea())
    }

    func cardRows(_ palette: Palette) -> some View {
        listRowBackground(palette.card).listRowSeparatorTint(palette.line)
    }
}
