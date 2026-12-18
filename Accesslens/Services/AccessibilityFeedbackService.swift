
import Foundation
import UIKit

// MARK: - Accessibility Feedback

@MainActor
enum AccessibilityFeedbackService {

    static var hapticsEnabled: Bool {

        UserDefaults.standard.bool(
            forKey: "accesslens.haptics"
        )
    }

    // MARK: - Successful Action

    static func success() {

        guard hapticsEnabled else {
            return
        }

        let generator =
            UINotificationFeedbackGenerator()

        generator.notificationOccurred(.success)
    }

    // MARK: - Scene Change

    static func sceneChanged() {

        guard hapticsEnabled else {
            return
        }

        let generator =
            UIImpactFeedbackGenerator(
                style: .medium
            )

        generator.impactOccurred()
    }

    // MARK: - VoiceOver

    @discardableResult
    static func announceToVoiceOver(
        _ message: String
    ) -> Bool {

        guard UIAccessibility.isVoiceOverRunning,
              !message.isEmpty else {

            return false
        }

        UIAccessibility.post(
            notification: .announcement,
            argument: message
        )

        return true
    }

    // MARK: - Explicit Haptic Test

    static func testHaptic() {

        let generator =
            UINotificationFeedbackGenerator()

        generator.notificationOccurred(.success)
    }
}

// MARK: - Stable Scene Feedback

@MainActor
final class SceneFeedbackService {

    private var candidate = ""
    private var consecutiveFrames = 0

    private var lastDeliveredScene = ""

    private var lastFeedbackTime =
        -Double.infinity

    private let cooldown = 8.0

    func observe(
        scene: String
    ) {

        guard AccessibilityFeedbackService
            .hapticsEnabled else {

            reset()
            return
        }

        if scene == candidate {

            consecutiveFrames = min(
                consecutiveFrames + 1,
                1000
            )

        } else {

            candidate = scene
            consecutiveFrames = 1
        }

        // Require two consecutive observations
        // of an already confirmed scene.

        guard consecutiveFrames >= 2 else {
            return
        }

        if scene.isEmpty {

            lastDeliveredScene = ""
            return
        }

        guard scene != lastDeliveredScene else {
            return
        }

        let now =
            ProcessInfo.processInfo.systemUptime

        guard now - lastFeedbackTime >=
            cooldown else {
            return
        }

        lastDeliveredScene = scene
        lastFeedbackTime = now

        AccessibilityFeedbackService
            .sceneChanged()
    }

    func reset() {

        candidate = ""
        consecutiveFrames = 0
        lastDeliveredScene = ""
    }
}

