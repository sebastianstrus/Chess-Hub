import Foundation
import StoreKit
import SwiftUI
import UIKit

// MARK: - Review Manager

/// Coordinates in-app App Store review prompts and the manual
/// "Rate App" action. Apple throttles `requestReview` to at most
/// 3 prompts per user per 365 days, but we also apply our own
/// heuristics so the prompt appears at a genuinely delightful
/// moment (right after solving a puzzle) rather than on cold launch.
enum ReviewManager {

    // MARK: Keys

    private enum Key {
        static let firstLaunchDate = "review.firstLaunchDate"
        static let solvedCount = "review.solvedCount"
        static let lastPromptDate = "review.lastPromptDate"
        static let lastPromptedVersion = "review.lastPromptedVersion"
    }

    // MARK: Tuning

    /// Wait until the user has had time to form an opinion.
    private static let minInstallAge: TimeInterval = 60 * 60 * 24 * 2 // 2 days
    /// Minimum number of solved puzzles before the very first prompt.
    private static let minSolvedForFirstPrompt = 3
    /// Trigger a re-prompt every N additional solves after the first.
    private static let solvedStride = 25
    /// Never prompt more often than this, regardless of Apple's limit.
    private static let minCooldown: TimeInterval = 60 * 60 * 24 * 60 // 60 days

    // App Store product page for the "Rate App" button in Settings.
    private static let appStoreID = "6760587736"

    // MARK: Lifecycle hooks

    /// Called from `PuzzleSolverView` when the player finishes a puzzle
    /// correctly. Requests a review if all heuristics agree.
    @MainActor
    static func puzzleSolved(in scene: UIWindowScene?) {
        ensureFirstLaunchDateSeeded()

        let defaults = UserDefaults.standard
        let newCount = defaults.integer(forKey: Key.solvedCount) + 1
        defaults.set(newCount, forKey: Key.solvedCount)

        guard shouldRequestReview(solvedCount: newCount) else { return }
        guard let scene else { return }

        AppStore.requestReview(in: scene)
        markPrompted()
    }

    // MARK: Manual action

    /// Opens the App Store review composer for the app.
    static func openWriteReviewPage() {
        guard let url = URL(string: "https://apps.apple.com/app/id\(appStoreID)?action=write-review") else {
            return
        }
        UIApplication.shared.open(url)
    }

    // MARK: Heuristics

    private static func shouldRequestReview(solvedCount: Int) -> Bool {
        let defaults = UserDefaults.standard

        // Only prompt after enough install age.
        let firstLaunch = defaults.object(forKey: Key.firstLaunchDate) as? Date ?? Date()
        guard Date().timeIntervalSince(firstLaunch) >= minInstallAge else { return false }

        // Don't re-prompt inside the same build/version.
        let currentVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        if let promptedVersion = defaults.string(forKey: Key.lastPromptedVersion),
           promptedVersion == currentVersion,
           let last = defaults.object(forKey: Key.lastPromptDate) as? Date,
           Date().timeIntervalSince(last) < minCooldown {
            return false
        }

        // Respect our own cooldown across versions.
        if let last = defaults.object(forKey: Key.lastPromptDate) as? Date,
           Date().timeIntervalSince(last) < minCooldown {
            return false
        }

        // First prompt: after the initial handful of solves.
        if defaults.object(forKey: Key.lastPromptDate) == nil {
            return solvedCount >= minSolvedForFirstPrompt
        }

        // Later prompts: every `solvedStride` solves past the first threshold.
        let solvesPastThreshold = solvedCount - minSolvedForFirstPrompt
        return solvesPastThreshold > 0 && solvesPastThreshold % solvedStride == 0
    }

    private static func ensureFirstLaunchDateSeeded() {
        let defaults = UserDefaults.standard
        if defaults.object(forKey: Key.firstLaunchDate) == nil {
            defaults.set(Date(), forKey: Key.firstLaunchDate)
        }
    }

    private static func markPrompted() {
        let defaults = UserDefaults.standard
        defaults.set(Date(), forKey: Key.lastPromptDate)
        let currentVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        defaults.set(currentVersion, forKey: Key.lastPromptedVersion)
    }
}
