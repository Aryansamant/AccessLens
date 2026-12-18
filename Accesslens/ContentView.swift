import SwiftUI

struct ContentView: View {

    // MARK: - Accessibility Preferences

    @AppStorage("accesslens.largeText")
    private var largeText = false

    @AppStorage("accesslens.highContrast")
    private var highContrast = false

    @AppStorage("accesslens.simpleHome")
    private var simpleHome = false

    @Environment(\.colorScheme)
    private var colorScheme

    @Environment(\.colorSchemeContrast)
    private var systemContrast

    @Environment(\.dynamicTypeSize)
    private var systemTextSize

    private var enhancedContrast: Bool {
        highContrast || systemContrast == .increased
    }

    // MARK: - Main View

    var body: some View {

        NavigationStack {

            ScrollView {

                VStack(alignment: .leading, spacing: 26) {

                    header

                    visionSection

                    intelligenceSection

                    accessibilitySection

                    if !simpleHome {

                        developerSection
                    }

                    footer
                }
                .padding(20)
                .frame(maxWidth: 650)
                .frame(maxWidth: .infinity)
            }
            .background(
                Color(uiColor: .systemGroupedBackground)
                    .ignoresSafeArea()
            )
            .navigationBarTitleDisplayMode(.inline)
        }
        .dynamicTypeSize(
            largeText
                ? max(systemTextSize, .xxxLarge)
                : systemTextSize
        )
    }

    // MARK: - Branding

    private var header: some View {

        VStack(spacing: 12) {

            Image("AccessLensLogo")
                .resizable()
                .scaledToFit()
                .frame(width: 104, height: 104)
                .clipShape(
                    RoundedRectangle(cornerRadius: 26)
                )
                .accessibilityHidden(true)

            Text("AccessLens")
                .font(.largeTitle.bold())
                .foregroundStyle(.primary)
                .accessibilityAddTraits(.isHeader)

            Text("See. Understand. Connect.")
                .font(.subheadline)
                .foregroundStyle(secondaryTextColor)
                .multilineTextAlignment(.center)

            if !simpleHome {

                Label(
                    "On-device intelligence",
                    systemImage: "lock.shield.fill"
                )
                .font(.caption.weight(.medium))
                .foregroundStyle(
                    enhancedContrast
                        ? Color.primary
                        : Color.green
                )
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background {

                    Capsule()
                        .fill(
                            Color.green.opacity(0.12)
                        )
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
    }

    // MARK: - Vision Section

    private var visionSection: some View {

        VStack(alignment: .leading, spacing: 14) {

            sectionTitle("Vision")

            NavigationLink {

                ObjectDetectionView()

            } label: {

                featureCard(
                    title: "Live Vision",
                    subtitle: "Recognize objects around you in real time",
                    icon: "viewfinder",
                    color: .blue
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Live Vision")
            .accessibilityHint(
                "Opens the camera for object recognition and spoken scene descriptions."
            )

            NavigationLink {

                ReadTextView()

            } label: {

                featureCard(
                    title: "Read Text",
                    subtitle: "Recognize text and listen to it aloud",
                    icon: "text.viewfinder",
                    color: .orange
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Read Text")
            .accessibilityHint(
                "Recognizes text from images and reads it aloud."
            )
        }
    }

    // MARK: - Intelligence Section

    private var intelligenceSection: some View {

        VStack(alignment: .leading, spacing: 14) {

            sectionTitle("Intelligence")

            NavigationLink {

                AskAIView()

            } label: {

                featureCard(
                    title: "Ask AI",
                    subtitle: "Understand documents, ask questions and use your voice",
                    icon: "sparkles",
                    color: .purple
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Ask AI")
            .accessibilityHint(
                "Opens the AI assistant with document import, conversation memory and voice support."
            )
        }
    }

    // MARK: - Accessibility Section

    private var accessibilitySection: some View {

        VStack(alignment: .leading, spacing: 14) {

            sectionTitle("Accessibility")

            NavigationLink {

                AccessibilitySettingsView()

            } label: {

                featureCard(
                    title: "Accessibility Settings",
                    subtitle: "Personalize text, contrast, haptics and navigation",
                    icon: "accessibility",
                    color: .teal
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Accessibility Settings")
            .accessibilityHint(
                "Adjust accessibility preferences for your experience."
            )
        }
    }

    // MARK: - Developer Tools

    private var developerSection: some View {

        VStack(alignment: .leading, spacing: 14) {

            sectionTitle("Developer Tools")

            NavigationLink {

                EvaluationLabView()

            } label: {

                featureCard(
                    title: "AI Evaluation Lab",
                    subtitle: "Evaluate AI accuracy, grounding and retrieval",
                    icon: "chart.bar.xaxis",
                    color: .indigo
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("AI Evaluation Lab")
            .accessibilityHint(
                "Opens the evaluation tools for measuring AI accuracy, retrieval and response performance."
            )

            NavigationLink {

                CameraBenchmarkView()

            } label: {

                featureCard(
                    title: "Camera Benchmark",
                    subtitle: "Measure latency and vision performance",
                    icon: "speedometer",
                    color: .pink
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Camera Benchmark")
            .accessibilityHint(
                "Opens the camera performance measurement tools."
            )
        }
    }

    // MARK: - Section Titles

    private func sectionTitle(
        _ title: String
    ) -> some View {

        Text(title)
            .font(.title3.bold())
            .foregroundStyle(.primary)
            .accessibilityAddTraits(.isHeader)
    }

    // MARK: - Reusable Feature Card

    private func featureCard(
        title: String,
        subtitle: String,
        icon: String,
        color: Color
    ) -> some View {

        ViewThatFits(in: .horizontal) {

            HStack(spacing: 16) {

                featureIcon(
                    icon,
                    color: color
                )

                featureText(
                    title: title,
                    subtitle: subtitle
                )

                Spacer(minLength: 8)

                Image(systemName: "chevron.right")
                    .font(
                        .subheadline.weight(.semibold)
                    )
                    .foregroundStyle(
                        secondaryTextColor
                    )
                    .accessibilityHidden(true)
            }

            VStack(
                alignment: .leading,
                spacing: 12
            ) {

                featureIcon(
                    icon,
                    color: color
                )

                featureText(
                    title: title,
                    subtitle: subtitle
                )
            }
        }
        .padding(18)
        .frame(
            maxWidth: .infinity,
            alignment: .leading
        )
        .frame(minHeight: 86)
        .background {

            RoundedRectangle(cornerRadius: 22)
                .fill(cardBackground)
        }
        .overlay {

            RoundedRectangle(cornerRadius: 22)
                .strokeBorder(
                    enhancedContrast
                        ? Color.primary
                        : Color.primary.opacity(0.08),
                    lineWidth: enhancedContrast ? 2 : 1
                )
        }
        .shadow(
            color: enhancedContrast
                ? .clear
                : .black.opacity(0.04),
            radius: 8,
            x: 0,
            y: 4
        )
        .contentShape(
            RoundedRectangle(cornerRadius: 22)
        )
    }

    // MARK: - Feature Icons

    private func featureIcon(
        _ icon: String,
        color: Color
    ) -> some View {

        Image(systemName: icon)
            .font(
                .system(
                    size: 25,
                    weight: .semibold
                )
            )
            .foregroundStyle(
                enhancedContrast
                    ? Color.primary
                    : color
            )
            .frame(
                width: 56,
                height: 56
            )
            .background {

                RoundedRectangle(cornerRadius: 17)
                    .fill(
                        enhancedContrast
                            ? Color.primary.opacity(0.12)
                            : color.opacity(0.12)
                    )
            }
            .accessibilityHidden(true)
    }

    // MARK: - Feature Text

    private func featureText(
        title: String,
        subtitle: String
    ) -> some View {

        VStack(alignment: .leading, spacing: 6) {

            Text(title)
                .font(.headline)
                .foregroundStyle(.primary)
                .fixedSize(
                    horizontal: false,
                    vertical: true
                )

            if !simpleHome {

                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(
                        secondaryTextColor
                    )
                    .fixedSize(
                        horizontal: false,
                        vertical: true
                    )
            }
        }
    }

    // MARK: - Adaptive Colors

    private var secondaryTextColor: Color {

        enhancedContrast
            ? Color.primary
            : Color.secondary
    }

    private var cardBackground: Color {

        if enhancedContrast {

            return colorScheme == .dark
                ? Color.black
                : Color.white
        }

        return Color(
            uiColor: .secondarySystemGroupedBackground
        )
    }

    // MARK: - Footer

    private var footer: some View {

        VStack(spacing: 8) {

            Image(systemName: "hand.heart.fill")
                .font(.title3)
                .accessibilityHidden(true)

            Text("Designed for everyone.")
                .font(.footnote.weight(.medium))

            Text("Built by Aryan Samant")
                .font(.caption)
        }
        .foregroundStyle(secondaryTextColor)
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
    }
}

// MARK: - Preview

#Preview {

    ContentView()
}
