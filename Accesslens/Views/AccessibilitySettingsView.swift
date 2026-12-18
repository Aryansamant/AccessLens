
import SwiftUI
import UIKit

struct AccessibilitySettingsView: View {

    @AppStorage("accesslens.largeText")
    private var largeText = false

    @AppStorage("accesslens.highContrast")
    private var highContrast = false

    @AppStorage("accesslens.simpleHome")
    private var simpleHome = false

    @AppStorage("accesslens.haptics")
    private var haptics = false

    @State private var speech = SpeechService()

    @Environment(\.colorSchemeContrast)
    private var systemContrast

    private var enhancedContrast: Bool {

        highContrast ||
        systemContrast == .increased
    }

    var body: some View {

        ScrollView {

            VStack(alignment: .leading, spacing: 24) {

                header

                displaySection

                feedbackSection

                testingSection

                systemAccessibilitySection

                if simpleHome {

                    developerToolsSection
                }

                resetSection
            }
            .padding(20)
        }
        .navigationTitle("Accessibility")
        .navigationBarTitleDisplayMode(.inline)

        .onDisappear {

            speech.stop()
        }
    }

    // MARK: - Header

    private var header: some View {

        VStack(alignment: .leading, spacing: 12) {

            Image(systemName: "accessibility")
                .font(.system(size: 48))
                .foregroundStyle(.blue)
                .accessibilityHidden(true)

            Text("Accessibility")
                .font(.largeTitle.bold())
                .accessibilityAddTraits(.isHeader)

            Text(
                "Customize AccessLens to suit your needs."
            )
            .font(.body)
            .foregroundStyle(.secondary)
        }
    }

    // MARK: - Display

    private var displaySection: some View {

        VStack(alignment: .leading, spacing: 16) {

            Text("Display & Navigation")
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)

            Toggle(isOn: $largeText) {

                settingLabel(
                    "Larger Text",
                    detail:
                        "Increase the minimum text size while respecting larger system settings.",
                    icon: "textformat.size"
                )
            }

            Divider()

            Toggle(isOn: $highContrast) {

                settingLabel(
                    "High Contrast",
                    detail:
                        "Strengthen outlines on home screen cards and live vision detection boxes.",
                    icon: "circle.lefthalf.filled"
                )
            }

            Divider()

            Toggle(isOn: $simpleHome) {

                settingLabel(
                    "Simplified Home",
                    detail:
                        "Show essential features on the home screen. Evaluation Lab remains available here.",
                    icon: "list.bullet"
                )
            }
        }
        .padding(18)
        .background(
            .background,
            in: RoundedRectangle(cornerRadius: 22)
        )
        .overlay {

            RoundedRectangle(cornerRadius: 22)
                .strokeBorder(
                    Color.primary.opacity(
                        enhancedContrast ? 1 : 0.12
                    ),
                    lineWidth:
                        enhancedContrast ? 2 : 1
                )
        }
    }

    // MARK: - Feedback

    private var feedbackSection: some View {

        VStack(alignment: .leading, spacing: 16) {

            Text("Feedback")
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)

            Toggle(isOn: $haptics) {

                settingLabel(
                    "Haptic Feedback",
                    detail:
                        "Feel stable scene changes and completed AI answers.",
                    icon: "waveform.path"
                )
            }

            Text(
                "Haptic signals are informational and must not be relied upon for safe navigation."
            )
            .font(.footnote)
            .foregroundStyle(.secondary)
        }
        .padding(18)
        .background(
            .regularMaterial,
            in: RoundedRectangle(cornerRadius: 22)
        )
    }

    // MARK: - Test Feedback

    private var testingSection: some View {

        VStack(alignment: .leading, spacing: 14) {

            Text("Test Accessibility")
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)

            Button {

                speech.stop()

                let message =
                    "Welcome to AccessLens. Your world, made accessible."

                if !AccessibilityFeedbackService
                    .announceToVoiceOver(message) {

                    speech.speak(text: message)
                }

            } label: {

                Label(
                    "Test Voice Feedback",
                    systemImage: "speaker.wave.2.fill"
                )
                .frame(
                    maxWidth: .infinity,
                    minHeight: 44
                )
            }
            .buttonStyle(.borderedProminent)
            .accessibilityHint(
                "Plays a sample spoken message."
            )

            Button {

                AccessibilityFeedbackService
                    .testHaptic()

            } label: {

                Label(
                    "Test Haptic Feedback",
                    systemImage: "waveform.path"
                )
                .frame(
                    maxWidth: .infinity,
                    minHeight: 44
                )
            }
            .buttonStyle(.bordered)
            .accessibilityHint(
                "Plays a sample vibration on supported devices."
            )

            Button {

                speech.stop()

            } label: {

                Label(
                    "Stop App Speech",
                    systemImage: "stop.fill"
                )
                .frame(
                    maxWidth: .infinity,
                    minHeight: 44
                )
            }
            .buttonStyle(.bordered)

            Text(
                "The haptic test works independently of the feedback preference, when supported by the device."
            )
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }

    // MARK: - System Accessibility

    private var systemAccessibilitySection: some View {

        VStack(alignment: .leading, spacing: 12) {

            Label(
                "iOS Accessibility",
                systemImage: "iphone"
            )
            .font(.title2.bold())
            .accessibilityAddTraits(.isHeader)

            Text(
                "AccessLens supports native accessibility controls. Enable VoiceOver, Voice Control, larger text and other assistive technologies in your iPhone settings."
            )
            .font(.body)

            Text(
                "Settings → Accessibility"
            )
            .font(.headline)

            Text(
                "System settings remain under your control."
            )
            .font(.footnote)
            .foregroundStyle(.secondary)
        }
        .padding(18)
        .background(
            .regularMaterial,
            in: RoundedRectangle(cornerRadius: 22)
        )
    }

    // MARK: - Developer Tools

    private var developerToolsSection: some View {

        VStack(alignment: .leading, spacing: 12) {

            Text("Developer Tools")
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)

            NavigationLink {

                EvaluationLabView()

            } label: {

                Label(
                    "Evaluation Lab",
                    systemImage: "chart.bar.xaxis"
                )
                .frame(
                    maxWidth: .infinity,
                    minHeight: 44
                )
            }
            .buttonStyle(.bordered)
        }
    }

    // MARK: - Reset Preferences

    private var resetSection: some View {

        Button(role: .destructive) {

            largeText = false
            highContrast = false
            simpleHome = false
            haptics = false

        } label: {

            Label(
                "Reset Accessibility Preferences",
                systemImage: "arrow.counterclockwise"
            )
            .frame(
                maxWidth: .infinity,
                minHeight: 44
            )
        }
        .buttonStyle(.bordered)
        .accessibilityHint(
            "Restores the default AccessLens preferences without changing iPhone settings."
        )
    }

    // MARK: - Reusable Setting Label

    private func settingLabel(
        _ title: String,
        detail: String,
        icon: String
    ) -> some View {

        VStack(alignment: .leading, spacing: 6) {

            Label(
                title,
                systemImage: icon
            )
            .font(.headline)

            Text(detail)
                .font(.subheadline)
                .foregroundStyle(
                    enhancedContrast
                    ? Color.primary
                    : Color.secondary
                )
        }
    }
}

#Preview {

    NavigationStack {

        AccessibilitySettingsView()
    }
}

