
import Foundation
import CoreGraphics

nonisolated struct DetectedObject: Identifiable, Sendable {

    let id = UUID()

    let label: String
    let confidence: Float
    let boundingBox: CGRect
}

nonisolated struct DetectionFrame: Sendable {

    let id = UUID()

    let objects: [DetectedObject]
    let imageSize: CGSize
    let latency: Double
    let rotationAngle: CGFloat
    let errorMessage: String?
}

