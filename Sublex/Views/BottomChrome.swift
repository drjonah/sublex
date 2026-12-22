import SwiftUI

struct BottomChrome: View {
    @Binding var tab: AppTab
    @Binding var searchActive: Bool
    @Binding var query: String
    @Binding var filter: HistoryFilter
    var onArchiveReselect: () -> Void
    @FocusState.Binding var searchFocused: Bool
    @Namespace private var glassNamespace

    var body: some View {
        VStack(spacing: 10) {
            if searchActive {
                filterChips
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
                searchBar
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            } else {
                HStack(spacing: 10) {
                    switcher
                    if tab == .archive {
                        searchOrb
                            .transition(.scale.combined(with: .opacity))
                    }
                }
                .transition(.opacity)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity)
        .background(SublexTheme.background.ignoresSafeArea(edges: .bottom))
        .animation(.spring(response: 0.38, dampingFraction: 0.86), value: searchActive)
        .animation(.spring(response: 0.38, dampingFraction: 0.86), value: tab)
    }

    private var switcher: some View {
        LiquidGlassGroup(spacing: 8) {
            HStack(spacing: 0) {
                tabButton(.today, title: "Today")
                tabButton(.archive, title: "Archive")
            }
            .padding(4)
            .frame(height: 52)
            .liquidGlass(in: Capsule())
        }
    }

    private var searchOrb: some View {
        LiquidGlassGroup(spacing: 8) {
            Button {
                searchActive = true
                searchFocused = true
            } label: {
                Image(systemName: "magnifyingglass")
                    .font(SublexTheme.label(18, weight: .medium))
                    .foregroundStyle(SublexTheme.foreground)
                    .frame(width: 52, height: 52)
            }
            .buttonStyle(.plain)
            .liquidGlass(in: Circle())
            .modifier(SearchGlassID(namespace: glassNamespace))
            .accessibilityLabel("Search learned words")
        }
    }

    private var searchBar: some View {
        LiquidGlassGroup(spacing: 8) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(SublexTheme.label(16, weight: .medium))
                    .foregroundStyle(SublexTheme.secondary)
                TextField("Search words, dates, parts of speech", text: $query)
                    .font(SublexTheme.body(16))
                    .foregroundStyle(SublexTheme.foreground)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($searchFocused)
                    .submitLabel(.search)
                Button {
                    query = ""
                    filter = .all
                    searchActive = false
                    searchFocused = false
                } label: {
                    Image(systemName: "xmark")
                        .font(SublexTheme.label(14, weight: .semibold))
                        .foregroundStyle(SublexTheme.foreground)
                        .frame(width: 28, height: 28)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close search")
            }
            .padding(.horizontal, 16)
            .frame(height: 52)
            .liquidGlass(in: Capsule())
            .modifier(SearchGlassID(namespace: glassNamespace))
        }
    }

    private var filterChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(HistoryFilter.allCases) { item in
                    Button {
                        filter = item
                    } label: {
                        Text(item.title)
                            .font(SublexTheme.label(13, weight: filter == item ? .semibold : .regular))
                            .foregroundStyle(filter == item ? SublexTheme.background : SublexTheme.foreground)
                            .padding(.horizontal, 10)
                            .frame(height: 32)
                            .background(filter == item ? SublexTheme.foreground : Color.clear, in: Capsule())
                            .overlay(Capsule().stroke(SublexTheme.hairline, lineWidth: SublexTheme.hairlineWidth))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(filter == item ? .isSelected : [])
                }
            }
            .padding(.horizontal, 2)
        }
    }

    private func tabButton(_ value: AppTab, title: String) -> some View {
        Button {
            if value == .archive && tab == .archive {
                if searchActive {
                    searchActive = false
                    searchFocused = false
                }
                onArchiveReselect()
            }
            tab = value
        } label: {
            Text(title)
                .font(SublexTheme.label(16, weight: tab == value ? .semibold : .regular))
                .foregroundStyle(tab == value ? SublexTheme.foreground : SublexTheme.secondary)
                .frame(maxWidth: .infinity, minHeight: 44)
                .padding(.horizontal, 18)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(tab == value ? .isSelected : [])
    }
}

private struct SearchGlassID: ViewModifier {
    var namespace: Namespace.ID

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.glassEffectID("archive-search", in: namespace)
        } else {
            content
        }
    }
}
