
import Foundation
import Vision

struct OCRService {

    static func recognizeText(
        from imageData: Data
    ) async throws -> String {

        var request = RecognizeTextRequest()

        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true

        let observations = try await request.perform(
            on: imageData,
            orientation: nil
        )

        let recognizedText = observations.compactMap {
            $0.topCandidates(1).first?.string
        }
        .joined(separator: "\n")

        return recognizedText
    }
}

