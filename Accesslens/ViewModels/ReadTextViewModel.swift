import Foundation
import Observation
import PhotosUI
import SwiftUI
import UIKit

/// Manages the reader's state and coordinates the OCR and speech services.
@MainActor
@Observable
final class ReadTextViewModel {
    private(set) var selectedImage: UIImage?
    private(set) var recognizedText = ""
    private(set) var isProcessing = false
    private(set) var errorMessage = ""
    var speechSpeed = 0.5

    private let speechService = SpeechService()

    func recognizePhoto(_ photo: PhotosPickerItem?) async {
        guard let photo else { return }
        guard !Task.isCancelled else { return }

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
            guard let data = try await photo.loadTransferable(type: Data.self) else {
                try Task.checkCancellation()
                errorMessage = "Unable to load image."
                return
            }
            try Task.checkCancellation()
            guard let image = UIImage(data: data) else {
                errorMessage = "Unable to decode image."
                return
            }
            selectedImage = image

            let result = try await OCRService.recognizeText(from: data)
            try Task.checkCancellation()

            if result.isEmpty {
                errorMessage = "No readable text found."
            } else {
                recognizedText = result
            }
        } catch is CancellationError {
            return
        } catch {
            guard !Task.isCancelled else { return }
            errorMessage = error.localizedDescription
        }
    }

    func readAloud() {
        speechService.speak(recognizedText, rate: speechSpeed)
    }

    func stopReading() {
        speechService.stop()
    }

    func copyText() {
        UIPasteboard.general.string = recognizedText
    }
}
