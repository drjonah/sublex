import Foundation
import GameKit
import SwiftUI
import UIKit

/// Testable Game Center surface. Production uses GameKit; tests inject a mock.
@MainActor
protocol GameCenterReporting: AnyObject {
    var isAuthenticated: Bool { get }
    func authenticate(completion: @escaping @MainActor () -> Void)
    func report(_ progress: [AchievementProgress])
}

/// Silent stand-in for previews, isolated launches, and unsigned hosts.
@MainActor
final class NoOpGameCenterReporting: GameCenterReporting {
    var isAuthenticated: Bool { false }
    func authenticate(completion: @escaping @MainActor () -> Void) {}
    func report(_ progress: [AchievementProgress]) {}
}

/// Live GameKit reporter. Never presents a sign-in sheet and never blocks the UI.
@MainActor
final class GameCenterManager: NSObject, GameCenterReporting {
    private(set) var isAuthenticated = false
    private var didInstallHandler = false
    private var pendingCompletions: [@MainActor () -> Void] = []

    override init() {
        super.init()
        hideAccessPoint()
    }

    func authenticate(completion: @escaping @MainActor () -> Void) {
        hideAccessPoint()
        if GKLocalPlayer.local.isAuthenticated {
            isAuthenticated = true
            completion()
            return
        }
        pendingCompletions.append(completion)
        guard !didInstallHandler else { return }
        didInstallHandler = true
        GKLocalPlayer.local.authenticateHandler = { [weak self] viewController, _ in
            // Drop the system sign-in controller. Sublex never forces Game Center login.
            _ = viewController
            Task { @MainActor in
                self?.finishAuthentication()
            }
        }
    }

    func report(_ progress: [AchievementProgress]) {
        hideAccessPoint()
        guard isAuthenticated, GKLocalPlayer.local.isAuthenticated, !progress.isEmpty else { return }
        let achievements = progress.map { item -> GKAchievement in
            let achievement = GKAchievement(identifier: item.id)
            achievement.percentComplete = item.percentComplete
            achievement.showsCompletionBanner = true
            return achievement
        }
        GKAchievement.report(achievements) { _ in }
    }

    private func finishAuthentication() {
        hideAccessPoint()
        isAuthenticated = GKLocalPlayer.local.isAuthenticated
        let completions = pendingCompletions
        pendingCompletions.removeAll()
        completions.forEach { $0() }
    }

    private func hideAccessPoint() {
        GKAccessPoint.shared.isActive = false
    }
}

/// Native Game Center achievements dashboard. Settings presents this as a sheet.
struct GameCenterAchievementsSheet: UIViewControllerRepresentable {
    @Environment(\.dismiss) private var dismiss

    func makeCoordinator() -> Coordinator {
        Coordinator(dismiss: dismiss)
    }

    func makeUIViewController(context: Context) -> GKGameCenterViewController {
        let controller = GKGameCenterViewController(state: .achievements)
        controller.gameCenterDelegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ uiViewController: GKGameCenterViewController, context: Context) {}

    final class Coordinator: NSObject, GKGameCenterControllerDelegate {
        private let dismiss: DismissAction

        init(dismiss: DismissAction) {
            self.dismiss = dismiss
        }

        func gameCenterViewControllerDidFinish(_ gameCenterViewController: GKGameCenterViewController) {
            dismiss()
        }
    }
}
