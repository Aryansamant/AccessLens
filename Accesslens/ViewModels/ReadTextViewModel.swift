
import SwiftUI
import Foundation
import PhotosUI
import Observation
import UIKit

@MainActor
@Observable
final class ReadTextViewModel {

    var selectedImage: UIImage?
    var recognizedText = ""
    var isProcessing = false
    var errorMessage = ""
    var speechSpeed: Double = 0.5

    private let speechService = SpeechService()

    // MARK: - Image Processing

    func processPhoto(
        _ photo: PhotosPickerItem?
    ) async {

        guard let photo else { return }

        speechService.stop()

        isProcessing = true
        errorMessage = ""
        recognizedText = ""
        selectedImage = nil

        defer {
            if !Task.isCancelled {
                isProcessing = false
            }
        }

        do {

            guard let data = try await photo
                .loadTransferable(type: Data.self) else {

                try Task.checkCancellation()

                errorMessage = "Unable to load image."
                return
            }

            try Task.checkCancellation()

            selectedImage = UIImage(data: data)

            let result = try await OCRService.recognizeText(
                from: data
            )

            try Task.checkCancellation()

            recognizedText = result

            if result.isEmpty {
                errorMessage = "No readable text found."
            }

        } catch is CancellationError {
            return

        } catch {

            guard !Task.isCancelled else { return }

            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Speech

    func readAloud() {

        speechService.speak(
            text: recognizedText,
            speed: Float(speechSpeed)
        )
    }

    func stopReading() {
        speechService.stop()
    }

    // MARK: - Copy Text

    func copyText() {
        UIPasteboard.general.string = recognizedText
    }
}

