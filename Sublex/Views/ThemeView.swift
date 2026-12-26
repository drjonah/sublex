import SwiftUI

struct ThemeView: View {
    let model: AppModel
    @Environment(\.palette) private var palette

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                preview
                Picker("Appearance", selection: model.binding(\.appearance)) {
                    ForEach(AppearanceMode.allCases) { Text($0.rawValue.capitalized).tag($0) }
                }
                .pickerStyle(.segmented)
                Text("Color")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(palette.secondary)
                    .accessibilityAddTraits(.isHeader)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 10)], spacing: 12) {
                    ForEach(ColorTheme.allCases, content: tile)
                }
                Text("Your theme also applies to the app icon, Home Screen widget and pinned words.")
                    .font(.footnote)
                    .foregroundStyle(palette.secondary)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
        }
        .background(palette.grouped.ignoresSafeArea())
        .navigationTitle("Theme")
        .navigationBarTitleDisplayMode(.inline)
        .sensoryFeedback(.selection, trigger: model.settings.theme)
    }

    private var preview: some View {
        WidgetWordView(snapshot: model.widgetPreview, palette: palette, isSmall: true)
            .padding(16)
            .frame(width: 170, height: 170)
            .background(palette.background, in: .rect(cornerRadius: 24))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 20)
            .background(Color(white: 0.3).gradient, in: .rect(cornerRadius: 24))
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Widget preview")
    }

    private func tile(_ theme: ColorTheme) -> some View {
        let colors = theme.palette(dark: palette.isDark)
        let selected = model.settings.theme == theme
        return Button {
            model.updateSettings { $0.theme = theme }
        } label: {
            VStack(spacing: 6) {
                HStack(spacing: 9) {
                    Text("Aa").font(SublexTheme.word(36)).foregroundStyle(colors.foreground)
                    Circle().fill(colors.accent).frame(width: 14, height: 14)
                }
                .frame(maxWidth: .infinity, minHeight: 84)
                .background(colors.background, in: .rect(cornerRadius: 16))
                .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(colors.line) }
                .padding(5)
                .overlay {
                    RoundedRectangle(cornerRadius: 21).strokeBorder(selected ? palette.accent : .clear, lineWidth: 2)
                }
                Text(theme.title).font(.subheadline.weight(.medium))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(theme.title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
