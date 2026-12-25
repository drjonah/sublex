import Foundation
import GameKit
import SwiftUI
import UIKit

/// Testable Game Center surface. Production uses GameKit; tests inject a mock.
@MainActor
protocol GameCenterReporting: AnyObject {
    var isAuthenticated: Bool { get }
    func authenticate(completion: @escaping @MainActor () -> Void)
    /// Presents the system sign-in screen when GameKit has supplied one.
    func presentSignIn() -> Bool
    func report(_ progress: [AchievementProgress])
}

/// Live GameKit reporter. Presents sign-in only when asked and never blocks the UI.
@MainActor
final class GameCenterManager: NSObject, GameCenterReporting {
    private(set) var isAuthenticated = false
    private var didInstallHandler = false
    private var authenticationChanged: (@MainActor () -> Void)?
    private var signInController: UIViewController?
    /// Percentages Game Center already holds for `storedPlayerID`. `nil` until loaded.
    private var stored: [String: Double]?
    private var storedPlayerID: String?
    private var pending: [AchievementProgress] = []
    private var isLoading = false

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
        isAuthenticated = false
        // GameKit can call the handler again after a later sign-in, so keep the latest callback.
        authenticationChanged = completion
        guard !didInstallHandler else { completion(); return }
        didInstallHandler = true
        GKLocalPlayer.local.authenticateHandler = { [weak self] viewController, _ in
            Task { @MainActor in
                // Hold the sign-in screen until the user taps Achievements.
                self?.signInController = viewController
                self?.finishAuthentication()
            }
        }
    }

    func presentSignIn() -> Bool {
        guard let controller = signInController, var presenter = Self.rootViewController else { return false }
        while let presented = presenter.presentedViewController { presenter = presented }
        // Use it once. GameKit supplies another if the player can try again.
        signInController = nil
        presenter.present(controller, animated: true)
        return true
    }

    private static var rootViewController: UIViewController? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }?
            .keyWindow?.rootViewController
    }

    /// Sends only progress beyond what Game Center holds. Reporting a finished
    /// achievement again can repeat its banner on every launch.
    func report(_ progress: [AchievementProgress]) {
        hideAccessPoint()
        guard isAuthenticated, GKLocalPlayer.local.isAuthenticated, !progress.isEmpty else { return }
        let playerID = GKLocalPlayer.local.gamePlayerID
        if storedPlayerID != playerID {
            storedPlayerID = playerID
            stored = nil
            isLoading = false
        }
        guard let stored else {
            pending = progress
            loadStored(for: playerID)
            return
        }
        let advanced = AchievementEvaluator.advanced(progress, beyond: stored)
        guard !advanced.isEmpty else { return }
        for item in advanced { self.stored?[item.id] = item.percentComplete }
        let achievements = advanced.map { item -> GKAchievement in
            let achievement = GKAchievement(identifier: item.id)
            achievement.percentComplete = item.percentComplete
            achievement.showsCompletionBanner = true
            return achievement
        }
        GKAchievement.report(achievements) { [weak self] error in
            guard error != nil else { return }
            // Reload before the next report so failed progress is sent again.
            Task { @MainActor in
                guard let self, self.storedPlayerID == playerID else { return }
                self.stored = nil
            }
        }
    }

    private func loadStored(for playerID: String) {
        guard !isLoading else { return }
        isLoading = true
        GKAchievement.loadAchievements { [weak self] achievements, error in
            let failed = error != nil
            let percentages = (achievements ?? []).map { ($0.identifier, $0.percentComplete) }
            Task { @MainActor in
                guard let self, self.storedPlayerID == playerID else { return }
                self.isLoading = false
                // Progress is cumulative, so the next activation or learned word retries.
                guard !failed else { return }
                self.stored = Dictionary(percentages, uniquingKeysWith: max)
                self.report(self.pending)
            }
        }
    }

    private func finishAuthentication() {
        hideAccessPoint()
        isAuthenticated = GKLocalPlayer.local.isAuthenticated
        authenticationChanged?()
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
