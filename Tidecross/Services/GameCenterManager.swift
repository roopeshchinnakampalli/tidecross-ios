import GameKit
import Observation
import UIKit

@MainActor
@Observable
final class GameCenterManager: NSObject {
    var isAuthenticated = false
    var playerDisplayName: String?

    enum LeaderboardID {
        static let totalPoints = "app.tidecross.lb.total_points"
        static func trackBestTime(_ trackID: String) -> String {
            "app.tidecross.lb.time.\(trackID)"
        }
    }

    func authenticate() {
        let localPlayer = GKLocalPlayer.local
        localPlayer.authenticateHandler = { [weak self] viewController, error in
            Task { @MainActor in
                guard let self else { return }
                if let vc = viewController {
                    self.topViewController()?.present(vc, animated: true)
                    return
                }
                if error == nil && localPlayer.isAuthenticated {
                    self.isAuthenticated = true
                    self.playerDisplayName = localPlayer.displayName
                } else {
                    self.isAuthenticated = false
                }
            }
        }
    }

    func submitRaceScores(summary: RaceSummary, totalPoints: Int) {
        guard isAuthenticated else { return }
        Task {
            try? await GKLeaderboard.submitScore(
                totalPoints,
                context: 0,
                player: GKLocalPlayer.local,
                leaderboardIDs: [LeaderboardID.totalPoints]
            )
            if !summary.washedOut && summary.finishTime > 0 {
                let centiseconds = Int((summary.finishTime * 100).rounded())
                try? await GKLeaderboard.submitScore(
                    centiseconds,
                    context: 0,
                    player: GKLocalPlayer.local,
                    leaderboardIDs: [LeaderboardID.trackBestTime(summary.track.id)]
                )
            }
        }
    }

    func openDashboard() {
        guard isAuthenticated else {
            authenticate()
            return
        }
        let vc = GKGameCenterViewController(state: .leaderboards)
        vc.gameCenterDelegate = self
        topViewController()?.present(vc, animated: true)
    }

    private func topViewController() -> UIViewController? {
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let root = scene.windows.first(where: { $0.isKeyWindow })?.rootViewController else {
            return nil
        }
        var current = root
        while let presented = current.presentedViewController {
            current = presented
        }
        return current
    }
}

extension GameCenterManager: GKGameCenterControllerDelegate {
    nonisolated func gameCenterViewControllerDidFinish(_ gameCenterViewController: GKGameCenterViewController) {
        Task { @MainActor in
            gameCenterViewController.dismiss(animated: true)
        }
    }
}
