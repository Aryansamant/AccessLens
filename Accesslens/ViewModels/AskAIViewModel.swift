
import SwiftUI
import Foundation
import Observation
import PhotosUI
import UIKit

@MainActor
@Observable
final class AskAIViewModel {

    var documentText = ""
    var question = ""
    var answer = ""
    var errorMessage = ""

    var selectedImage: UIImage?

    var isScanning = false
    var isGenerating = false
    var isAIAvailable = false

    var aiStatus = "Checking AI availability..."
    var generationTime: Double = 0

    private let aiService = AIService()
    private let speechService = SpeechService()

    var isBusy: Bool {
        isScanning || isGenerating
    }

    // MARK: - Check AI Availability

    func checkAvailability() {

        isAIAvailable = aiService.isAvailable
        aiStatus = aiService.statusMessage
    }

    // MARK: - Scan Document

    func processPhoto(
        _ photo: PhotosPickerItem?
    ) async {

        guard let photo else { return }
        guard !isBusy else { return }

        speechService.stop()

        isScanning = true
        errorMessage = ""
        documentText = ""
        answer = ""
        selectedImage = nil
        generationTime = 0

        defer {
            isScanning = false
        }

        do {

            guard let data = try await photo
                .loadTransferable(type: Data.self) else {

                errorMessage = "Unable to load image."
                return
            }

            try Task.checkCancellation()

            selectedImage = UIImage(data: data)

            let text = try await OCRService.recognizeText(
                from: data
            )

            try Task.checkCancellation()

            documentText = text

            if text.isEmpty {
                errorMessage = "No readable text found."
            }

        } catch is CancellationError {

            return

        } catch {

            guard !Task.isCancelled else { return }

            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Generate AI Answer

    func generate() async {

        guard !isBusy else { return }

        checkAvailability()

        guard isAIAvailable else {
            errorMessage = aiStatus
            return
        }

        speechService.stop()

        isGenerating = true
        errorMessage = ""
        answer = ""
        generationTime = 0

        let startTime = ProcessInfo.processInfo.systemUptime

        defer {
            isGenerating = false
        }

        do {

            let result = try await aiService.generateAnswer(
                question: question,
                document: documentText
            )

            try Task.checkCancellation()

            answer = result

            generationTime =
                ProcessInfo.processInfo.systemUptime
                - startTime

        } catch is CancellationError {

            return

        } catch {

            guard !Task.isCancelled else { return }

            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Speech

    func readAnswer() {

        speechService.speak(text: answer)
    }

    func stopSpeaking() {

        speechService.stop()
    }

    // MARK: - Copy Answer

    func copyAnswer() {

        UIPasteboard.general.string = answer
    }

    // MARK: - Reset Document

    func clearDocument() {

        guard !isBusy else { return }

        speechService.stop()

        selectedImage = nil
        documentText = ""
        question = ""
        answer = ""
        errorMessage = ""
        generationTime = 0
    }
}
