
import Foundation
import CoreGraphics
import CoreVideo
import CoreML
import Vision

nonisolated final class ObjectDetectionService {

    private let request: VNCoreMLRequest

    init() throws {

        guard let modelURL = Bundle.main.url(
            forResource: "YOLOv3TinyFP16",
            withExtension: "mlmodelc"
        ) else {
            throw NSError(
                domain: "AccessLens",
                code: 1,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "YOLO model missing from app target."
                ]
            )
        }

        let configuration = MLModelConfiguration()
        configuration.computeUnits = .all

        let model = try MLModel(
            contentsOf: modelURL,
            configuration: configuration
        )

        let visionModel = try VNCoreMLModel(for: model)

        request = VNCoreMLRequest(model: visionModel)
        request.imageCropAndScaleOption = .scaleFill
    }

    func detect(
        pixelBuffer: CVPixelBuffer
    ) throws -> [DetectedObject] {

        let handler = VNImageRequestHandler(
            cvPixelBuffer: pixelBuffer,
            orientation: .up,
            options: [:]
        )

        try handler.perform([request])

        guard let results =
            request.results as? [VNRecognizedObjectObservation]
        else {
            return []
        }

        return results.compactMap { observation in

            guard let label = observation.labels.first,
                  label.confidence >= 0.45 else {
                return nil
            }

            return DetectedObject(
                label: label.identifier,
                confidence: label.confidence,
                boundingBox: observation.boundingBox
            )
        }
        .sorted {
            $0.confidence > $1.confidence
        }
    }
}

