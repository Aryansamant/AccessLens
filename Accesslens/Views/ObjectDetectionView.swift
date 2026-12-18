import SwiftUI
import AVFoundation
import UIKit

struct ObjectDetectionView: View {

    @State private var camera = CameraService()
    @State private var tracker = ObjectTrackingService()
    @State private var speech = SpeechService()

    @State private var sceneFeedback = SceneFeedbackService()

    @State private var viewportSize: CGSize = .zero
    @State private var autoAnnounce = false

    @AppStorage("accesslens.highContrast")
    private var highContrast = false

    @Environment(\.colorSchemeContrast)
    private var systemContrast

    private var enhancedContrast: Bool {
        highContrast || systemContrast == .increased
    }

    // MARK: - Main View

    var body: some View {

        ScrollView {

            VStack(alignment: .leading, spacing: 20) {

                header

                cameraSection

                sceneSection

                controlsSection

                detectedObjectsSection
            }
            .padding()
        }
        .navigationTitle("Live Vision")
        .navigationBarTitleDisplayMode(.inline)
        .background(
            Color(uiColor: .systemGroupedBackground)
        )
        .task {

            await camera.start()
        }
        .onChange(
            of: camera.frame?.id,
            initial: true
        ) { _, _ in

            processFrame()
        }
        .onChange(of: autoAnnounce) { _, enabled in

            if !enabled {

                speech.stop()
            }
        }
        .onDisappear {

            camera.stop()

            tracker.reset()

            sceneFeedback.reset()

            speech.stop()
        }
    }

    // MARK: - Header

    private var header: some View {

        VStack(alignment: .leading, spacing: 8) {

            Label(
                "Intelligent Vision",
                systemImage: "viewfinder"
            )
            .font(.title2.bold())
            .accessibilityAddTraits(.isHeader)

            Text(
                "Recognize objects and understand what is around you using on-device intelligence."
            )
            .font(.subheadline)
            .foregroundStyle(.secondary)

            HStack(spacing: 7) {

                Circle()
                    .fill(
                        camera.isRunning
                            ? Color.green
                            : Color.orange
                    )
                    .frame(width: 9, height: 9)
                    .accessibilityHidden(true)

                Text(
                    camera.isRunning
                        ? "Camera active"
                        : "Camera inactive"
                )
                .font(.caption.weight(.medium))
            }

            if let status = nonEmpty(camera.statusMessage) {

                Text(status)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - Camera Preview

    private var cameraSection: some View {

        GeometryReader { geometry in

            ZStack {

                Color.black

                CameraPreview(
                    session: camera.session,
                    onRotation: { angle in

                        Task { @MainActor in

                            camera.updateRotation(angle)
                        }
                    }
                )

                if let frame = camera.frame {

                    ForEach(
                        tracker.visibleTracks,
                        id: \.id
                    ) { object in

                        detectionBox(
                            object: object,
                            frame: frame,
                            viewport: geometry.size
                        )
                    }
                }

                if !camera.isRunning {

                    VStack(spacing: 12) {

                        ProgressView()
                            .tint(.white)

                        Text("Starting camera")
                            .foregroundStyle(.white)
                            .font(.subheadline)
                    }
                }

                VStack {

                    HStack {

                        Spacer()

                        Label(
                            camera.isRunning
                                ? "LIVE"
                                : "OFFLINE",
                            systemImage: "circle.fill"
                        )
                        .font(.caption.bold())
                        .foregroundStyle(.white)
                        .padding(9)
                        .background(
                            .black.opacity(0.7),
                            in: Capsule()
                        )
                    }

                    Spacer()
                }
                .padding(12)
            }
            .clipped()
            .onAppear {

                viewportSize = geometry.size

                processFrame()
            }
            .onChange(of: geometry.size) { _, size in

                viewportSize = size

                processFrame()
            }
        }
        .frame(height: 350)
        .clipShape(
            RoundedRectangle(cornerRadius: 24)
        )
        .accessibilityHidden(true)
    }

    // MARK: - Detection Bounding Box

    @ViewBuilder
    private func detectionBox(
        object: TrackedObject,
        frame: DetectionFrame,
        viewport: CGSize
    ) -> some View {

        let rect = LiveVisionGeometry.previewRect(
            for: object.boundingBox,
            imageSize: frame.imageSize,
            viewport: viewport
        )

        let color: Color = object.isConfirmed
            ? .green
            : .yellow

        if !rect.isNull &&
            !rect.isEmpty &&
            rect.width > 1 &&
            rect.height > 1 {

            RoundedRectangle(cornerRadius: 8)

                .strokeBorder(
                    color,
                    style: StrokeStyle(
                        lineWidth: enhancedContrast ? 4 : 2,
                        dash: object.isConfirmed
                            ? []
                            : [6, 4]
                    )
                )
                .frame(
                    width: rect.width,
                    height: rect.height
                )
                .overlay(alignment: .topLeading) {

                    Text(
                        "\(object.label.capitalized) \(Int(object.confidence * 100))%"
                    )
                    .font(.caption2.bold())
                    .foregroundStyle(.black)
                    .padding(5)
                    .background(color)
                    .clipShape(
                        RoundedRectangle(cornerRadius: 5)
                    )
                    .fixedSize()
                }
                .position(
                    x: rect.midX,
                    y: rect.midY
                )
                .accessibilityHidden(true)
        }
    }

    // MARK: - Scene Understanding

    private var sceneSection: some View {

        VStack(alignment: .leading, spacing: 12) {

            Label(
                "Scene Understanding",
                systemImage: "sparkles"
            )
            .font(.headline)
            .accessibilityAddTraits(.isHeader)

            Text(currentScene)
                .font(.body)
                .foregroundStyle(.primary)
                .fixedSize(
                    horizontal: false,
                    vertical: true
                )
                .accessibilityLabel(
                    "Current scene: \(currentScene)"
                )

            Text(
                "Dashed yellow boxes are tentative. Solid green boxes are confirmed."
            )
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .frame(
            maxWidth: .infinity,
            alignment: .leading
        )
        .padding()
        .background(
            Color(
                uiColor: .secondarySystemGroupedBackground
            ),
            in: RoundedRectangle(cornerRadius: 18)
        )
        .overlay {

            if enhancedContrast {

                RoundedRectangle(cornerRadius: 18)
                    .strokeBorder(
                        Color.primary,
                        lineWidth: 2
                    )
            }
        }
    }

    // MARK: - Voice Controls

    private var controlsSection: some View {

        VStack(spacing: 16) {

            Toggle(
                "Automatic Announcements",
                isOn: $autoAnnounce
            )
            .accessibilityHint(
                "Automatically announces changes in recognized objects."
            )

            Button {

                describeScene()

            } label: {

                Label(
                    "Describe Scene",
                    systemImage: "speaker.wave.2.fill"
                )
                .frame(maxWidth: .infinity)
                .padding(.vertical, 5)
            }
            .buttonStyle(.borderedProminent)
            .accessibilityHint(
                "Reads the currently recognized scene aloud."
            )

            Button {

                speech.stop()

            } label: {

                Label(
                    "Stop Speaking",
                    systemImage: "stop.circle"
                )
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .accessibilityHint(
                "Stops AccessLens speech playback."
            )
        }
        .padding()
        .background(
            Color(
                uiColor: .secondarySystemGroupedBackground
            ),
            in: RoundedRectangle(cornerRadius: 18)
        )
    }

    // MARK: - Detected Objects

    private var detectedObjectsSection: some View {

        VStack(alignment: .leading, spacing: 12) {

            Text("Detected Objects")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)

            if tracker.visibleTracks.isEmpty {

                ContentUnavailableView(
                    "No Objects Detected",
                    systemImage: "viewfinder",
                    description: Text(
                        "Point the camera toward a recognizable object."
                    )
                )

            } else {

                ForEach(
                    tracker.visibleTracks,
                    id: \.id
                ) { object in

                    objectRow(object)
                }
            }
        }
    }

    // MARK: - Individual Object Row

    private func objectRow(
        _ object: TrackedObject
    ) -> some View {

        let region = object.region?
            .rawValue.capitalized ?? "Unknown"

        return HStack(spacing: 14) {

            Image(
                systemName: object.isConfirmed
                    ? "checkmark.circle.fill"
                    : "circle.dashed"
            )
            .font(.title2)
            .foregroundStyle(
                object.isConfirmed
                    ? Color.green
                    : Color.orange
            )
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 5) {

                Text(object.label.capitalized)
                    .font(.headline)

                Text(
                    "\(region) · \(object.isConfirmed ? "Confirmed" : "Tentative")"
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            Spacer()

            Text(
                "\(Int(object.confidence * 100))%"
            )
            .font(.subheadline.bold())
        }
        .padding()
        .background(
            Color(
                uiColor: .secondarySystemGroupedBackground
            ),
            in: RoundedRectangle(cornerRadius: 14)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "\(object.label), \(region), \(Int(object.confidence * 100)) percent confidence, \(object.isConfirmed ? "confirmed" : "tentative")"
        )
    }

    // MARK: - Current Scene

    private var currentScene: String {

        let description = tracker.sceneDescription

        return description
            .trimmingCharacters(
                in: .whitespacesAndNewlines
            )
            .isEmpty
            ? "No stable objects recognized yet."
            : description
    }

    // MARK: - Frame Processing

    private func processFrame() {

        guard let frame = camera.frame else {

            tracker.reset()

            sceneFeedback.reset()

            return
        }

        guard viewportSize.width > 0,
              viewportSize.height > 0 else {

            return
        }

        tracker.update(
            frame: frame,
            viewport: viewportSize
        )

        if tracker.visibleTracks.contains(
            where: { $0.isConfirmed }
        ) {

            sceneFeedback.observe(
                scene: tracker.sceneDescription
            )

        } else {

            sceneFeedback.reset()
        }

        announceIfNeeded()
    }

    // MARK: - Automatic Announcements

    private func announceIfNeeded() {

        guard autoAnnounce else {
            return
        }

        guard let announcement =
                tracker.nextAnnouncement() else {

            return
        }

        deliverAnnouncement(announcement)
    }

    // MARK: - Manual Description

    private func describeScene() {

        tracker.markManualAnnouncement()

        deliverAnnouncement(currentScene)
    }

    // MARK: - VoiceOver and Speech

    private func deliverAnnouncement(
        _ announcement: String
    ) {

        guard !announcement.isEmpty else {
            return
        }

        if !AccessibilityFeedbackService
            .announceToVoiceOver(announcement) {

            speech.speak(text: announcement)
        }
    }

    // MARK: - Utility

    private func nonEmpty(
        _ value: String?
    ) -> String? {

        guard let value,
              !value.isEmpty else {

            return nil
        }

        return value
    }
}

#Preview {

    NavigationStack {

        ObjectDetectionView()
    }
}
