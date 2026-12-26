import UIKit

@MainActor
protocol AppIconChanging: AnyObject {
    func match(_ theme: ColorTheme)
}

/// Keeps the Home Screen icon the same color as the theme. iOS shows its own notice after each change.
@MainActor
final class AppIconManager: AppIconChanging {
    private let currentName: @MainActor () -> String?
    private let setName: @MainActor (String?) async throws -> Void
    private var wanted = ColorTheme.mono
    private var isChanging = false

    init(currentName: @escaping @MainActor () -> String? = { UIApplication.shared.alternateIconName },
         setName: @escaping @MainActor (String?) async throws -> Void = {
             try await UIApplication.shared.setAlternateIconName($0)
         }) {
        self.currentName = currentName
        self.setName = setName
    }

    /// iOS rejects overlapping changes, so make one at a time and finish on the latest theme.
    /// If iOS refuses one, the next activation or theme change tries again.
    func match(_ theme: ColorTheme) {
        wanted = theme
        guard !isChanging, currentName() != theme.iconName else { return }
        isChanging = true
        Task {
            var tried: ColorTheme?
            while tried != wanted {
                let next = wanted
                tried = next
                if currentName() != next.iconName { try? await setName(next.iconName) }
            }
            isChanging = false
        }
    }
}
