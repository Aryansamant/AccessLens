
import Foundation
import CoreGraphics
import Observation

// MARK: - Spatial Position

nonisolated enum ObjectRegion: String, CaseIterable, Sendable {

    case left
    case center
    case right

    var spokenLocation: String {

        switch self {

        case .left:
            return "on the left"

        case .center:
            return "in the center"

        case .right:
            return "on the right"
        }
    }
}

// MARK: - Tracked Object

nonisolated struct TrackedObject: Identifiable, Sendable {

    let id: Int

    var label: String
    var confidence: Float
    var boundingBox: CGRect

    var hits: Int
    var missedFrames: Int

    var region: ObjectRegion?

    var isConfirmed: Bool {

        hits >= 3 && missedFrames == 0
    }
}

// MARK: - Camera Geometry

nonisolated enum LiveVisionGeometry {

    static func previewRect(
        for box: CGRect,
        imageSize: CGSize,
        viewport: CGSize
    ) -> CGRect {

        guard imageSize.width > 0,
              imageSize.height > 0,
              viewport.width > 0,
              viewport.height > 0 else {
            return .zero
        }

        // Match AVCaptureVideoPreviewLayer resizeAspectFill.

        let scale = max(
            viewport.width / imageSize.width,
            viewport.height / imageSize.height
        )

        let scaledWidth = imageSize.width * scale
        let scaledHeight = imageSize.height * scale

        let offsetX =
            (viewport.width - scaledWidth) / 2

        let offsetY =
            (viewport.height - scaledHeight) / 2

        return CGRect(
            x: box.minX * scaledWidth + offsetX,
            y: (1 - box.maxY) * scaledHeight + offsetY,
            width: box.width * scaledWidth,
            height: box.height * scaledHeight
        )
    }

    static func region(
        for box: CGRect,
        imageSize: CGSize,
        viewport: CGSize,
        previous: ObjectRegion?
    ) -> ObjectRegion? {

        let projected = previewRect(
            for: box,
            imageSize: imageSize,
            viewport: viewport
        )

        let visible = projected.intersection(
            CGRect(origin: .zero, size: viewport)
        )

        guard !visible.isNull,
              !visible.isEmpty,
              viewport.width > 0 else {
            return nil
        }

        let x = visible.midX / viewport.width

        // Hysteresis reduces unstable left/right changes.

        if previous == .left && x < 0.38 {
            return .left
        }

        if previous == .right && x > 0.62 {
            return .right
        }

        if previous == .center &&
            x > 0.29 && x < 0.71 {
            return .center
        }

        if x < 1.0 / 3.0 {
            return .left
        }

        if x > 2.0 / 3.0 {
            return .right
        }

        return .center
    }
}

// MARK: - Object Tracking Service

@MainActor
@Observable
final class ObjectTrackingService {

    private(set) var tracks: [TrackedObject] = []

    private var nextID = 1

    private var lastImageSize: CGSize?
    private var lastRotation: CGFloat?

    private var candidateScene = ""
    private var candidateFrames = 0

    private var lastSpokenScene = ""
    private var lastAnnouncementTime =
        -Double.infinity

    // MARK: - Configuration

    private let minimumConfidence: Float = 0.50
    private let maximumMissedFrames = 3
    private let announcementCooldown = 8.0

    var visibleTracks: [TrackedObject] {

        tracks.filter {

            $0.missedFrames == 0 &&
            $0.region != nil
        }
    }

    var confirmedTracks: [TrackedObject] {

        visibleTracks.filter(\.isConfirmed)
    }

    // MARK: - Process New Frame

    func update(
        frame: DetectionFrame,
        viewport: CGSize
    ) {

        guard frame.errorMessage == nil,
              viewport.width > 0,
              viewport.height > 0 else {

            reset()
            return
        }

        // Reset identities when camera orientation changes.

        if lastImageSize != frame.imageSize ||
            lastRotation != frame.rotationAngle {

            reset()

            lastImageSize = frame.imageSize
            lastRotation = frame.rotationAngle
        }

        let detections = Array(
            frame.objects
                .filter {
                    $0.confidence >= minimumConfidence
                }
                .sorted {
                    $0.confidence > $1.confidence
                }
                .prefix(20)
        )

        let oldTracks = tracks

        var candidates: [
            (
                trackIndex: Int,
                detectionIndex: Int,
                score: CGFloat
            )
        ] = []

        // Build possible track-to-detection matches.

        for (trackIndex, track) in
            oldTracks.enumerated() {

            for (detectionIndex, detection) in
                detections.enumerated() {

                guard track.label == detection.label else {
                    continue
                }

                let overlap = intersectionOverUnion(
                    track.boundingBox,
                    detection.boundingBox
                )

                let distance = centerDistance(
                    track.boundingBox,
                    detection.boundingBox
                )

                let areaA =
                    track.boundingBox.width *
                    track.boundingBox.height

                let areaB =
                    detection.boundingBox.width *
                    detection.boundingBox.height

                let areaRatio =
                    min(areaA, areaB) /
                    max(max(areaA, areaB), 0.0001)

                guard overlap >= 0.15 ||
                    (distance <= 0.10 && areaRatio >= 0.30)
                else {
                    continue
                }

                let proximity = max(
                    0,
                    1 - distance / 0.20
                )

                let score = overlap + 0.30 * proximity

                candidates.append(
                    (
                        trackIndex,
                        detectionIndex,
                        score
                    )
                )
            }
        }

        // Greedy one-to-one assignment.

        candidates.sort {

            if $0.score == $1.score {

                if $0.trackIndex == $1.trackIndex {
                    return $0.detectionIndex <
                        $1.detectionIndex
                }

                return $0.trackIndex < $1.trackIndex
            }

            return $0.score > $1.score
        }

        var usedTracks = Set<Int>()
        var usedDetections = Set<Int>()

        var updatedTracks: [TrackedObject] = []

        for candidate in candidates {

            guard !usedTracks.contains(
                candidate.trackIndex
            ),
            !usedDetections.contains(
                candidate.detectionIndex
            ) else {
                continue
            }

            var track =
                oldTracks[candidate.trackIndex]

            let detection =
                detections[candidate.detectionIndex]

            let wasMissing = track.missedFrames > 0

            track.boundingBox = wasMissing
                ? detection.boundingBox
                : smooth(
                    old: track.boundingBox,
                    new: detection.boundingBox
                )

            track.confidence =
                0.35 * track.confidence +
                0.65 * detection.confidence

            track.hits = wasMissing
                ? 1
                : min(track.hits + 1, 1000)

            track.missedFrames = 0

            track.region = LiveVisionGeometry.region(
                for: track.boundingBox,
                imageSize: frame.imageSize,
                viewport: viewport,
                previous: track.region
            )

            updatedTracks.append(track)

            usedTracks.insert(candidate.trackIndex)

            usedDetections.insert(
                candidate.detectionIndex
            )
        }

        // Retain briefly missing identities.

        for (index, var track) in
            oldTracks.enumerated() {

            guard !usedTracks.contains(index) else {
                continue
            }

            track.missedFrames += 1
            track.hits = 0

            if track.missedFrames <= maximumMissedFrames {

                updatedTracks.append(track)
            }
        }

        // Register newly detected objects.

        for (index, detection) in
            detections.enumerated() {

            guard !usedDetections.contains(index) else {
                continue
            }

            let region = LiveVisionGeometry.region(
                for: detection.boundingBox,
                imageSize: frame.imageSize,
                viewport: viewport,
                previous: nil
            )

            updatedTracks.append(
                TrackedObject(
                    id: nextID,
                    label: detection.label,
                    confidence: detection.confidence,
                    boundingBox: detection.boundingBox,
                    hits: 1,
                    missedFrames: 0,
                    region: region
                )
            )

            nextID += 1
        }

        tracks = updatedTracks.sorted {
            $0.id < $1.id
        }

        updateSceneStability()
    }

    // MARK: - IoU

    private func intersectionOverUnion(
        _ a: CGRect,
        _ b: CGRect
    ) -> CGFloat {

        let intersection = a.intersection(b)

        guard !intersection.isNull,
              !intersection.isEmpty else {
            return 0
        }

        let intersectionArea =
            intersection.width * intersection.height

        let areaA = a.width * a.height
        let areaB = b.width * b.height

        let union = areaA + areaB - intersectionArea

        guard union > 0 else {
            return 0
        }

        return intersectionArea / union
    }

    // MARK: - Center Distance

    private func centerDistance(
        _ a: CGRect,
        _ b: CGRect
    ) -> CGFloat {

        let dx = a.midX - b.midX
        let dy = a.midY - b.midY

        return (dx * dx + dy * dy).squareRoot()
    }

    // MARK: - Bounding Box Smoothing

    private func smooth(
        old: CGRect,
        new: CGRect
    ) -> CGRect {

        let alpha: CGFloat = 0.65

        return CGRect(
            x: old.minX * (1 - alpha) +
                new.minX * alpha,

            y: old.minY * (1 - alpha) +
                new.minY * alpha,

            width: old.width * (1 - alpha) +
                new.width * alpha,

            height: old.height * (1 - alpha) +
                new.height * alpha
        )
    }

    // MARK: - Scene Description

    var sceneDescription: String {

        var phrases: [String] = []

        for region in ObjectRegion.allCases {

            let objects = confirmedTracks.filter {
                $0.region == region
            }

            let grouped = Dictionary(
                grouping: objects,
                by: \.label
            )

            for label in grouped.keys.sorted() {

                let count = grouped[label]?.count ?? 0

                if count == 1 {

                    phrases.append(
                        "\(label) \(region.spokenLocation)"
                    )

                } else if count > 1 {

                    phrases.append(
                        "\(count) \(label) detections \(region.spokenLocation)"
                    )
                }
            }
        }

        guard !phrases.isEmpty else {
            return ""
        }

        let description = phrases
            .prefix(5)
            .joined(separator: ", ")

        let suffix = phrases.count > 5
            ? ", and other detections."
            : "."

        return "Detected: " + description + suffix
    }

    // MARK: - Scene Stability

    private func updateSceneStability() {

        let current = sceneDescription

        if current == candidateScene {

            candidateFrames = min(
                candidateFrames + 1,
                1000
            )

        } else {

            candidateScene = current
            candidateFrames = 1
        }

        if candidateFrames >= 2 &&
            candidateScene.isEmpty {

            lastSpokenScene = ""
        }
    }

    // MARK: - Smart Announcements

    func nextAnnouncement() -> String? {

        guard candidateFrames >= 2,
              !candidateScene.isEmpty,
              candidateScene != lastSpokenScene else {
            return nil
        }

        let now = ProcessInfo.processInfo.systemUptime

        guard now - lastAnnouncementTime >=
            announcementCooldown else {
            return nil
        }

        lastSpokenScene = candidateScene
        lastAnnouncementTime = now

        return candidateScene
    }

    func markManualAnnouncement() {

        lastSpokenScene = sceneDescription

        lastAnnouncementTime =
            ProcessInfo.processInfo.systemUptime
    }

    // MARK: - Reset

    func reset() {

        tracks = []

        lastImageSize = nil
        lastRotation = nil

        candidateScene = ""
        candidateFrames = 0
        lastSpokenScene = ""
    }
}

