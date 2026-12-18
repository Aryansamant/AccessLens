
import SwiftUI
import Foundation
import Observation
import PhotosUI
import UIKit

@MainActor
@Observable
final class AskAIViewModel {

    // MARK: - Document State

    private(set) var documentText = ""

    var question = ""
    var errorMessage = ""

    var selectedImage: UIImage?

    var pdfFileName = ""
    var pdfPages: [String] = []
    var selectedPage = 0

    // MARK: - Conversation State

    private(set) var turns: [ConversationTurn] = []

    var rememberContext = true

    private(set) var status = ""

    // MARK: - Processing State

    var isScanning = false
    var isGenerating = false
    var isAIAvailable = false

    var aiStatus = "Checking AI availability..."

    // MARK: - Services

    private let aiService = AIService()
    private let speechService = SpeechService()

    private let conversationService =
        ConversationService()

    private var ragService = RAGService()

    private let maximumHistory = 30

    // MARK: - Computed Properties

    var isBusy: Bool {

        isScanning || isGenerating
    }

    var pdfPageCount: Int {

        pdfPages.count
    }

    var isFullPDF: Bool {

        !pdfPages.isEmpty &&
        selectedPage == 0
    }

    var unreadablePageCount: Int {

        pdfPages.filter {
            $0.isEmpty
        }.count
    }

    var documentTooLong: Bool {

        documentText.utf8.count > 6000
    }

    var canAsk: Bool {

        isAIAvailable &&
        !isBusy &&
        (isFullPDF || !documentTooLong) &&
        !documentText.trimmingCharacters(
            in: .whitespacesAndNewlines
        ).isEmpty
    }

    var canSummarize: Bool {

        canAsk && !documentTooLong
    }

    // MARK: - AI Availability

    func checkAvailability() {

        isAIAvailable = aiService.isAvailable
        aiStatus = aiService.statusMessage
    }

    // MARK: - Import Photo

    func processPhoto(
        _ photo: PhotosPickerItem?
    ) async {

        guard let photo,
              !isBusy else {
            return
        }

        resetContent()

        isScanning = true
        status = "Reading photo..."

        defer {

            isScanning = false
            status = ""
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

                errorMessage =
                    "No readable text was found."
            }

        } catch is CancellationError {

            return

        } catch {

            guard !Task.isCancelled else {
                return
            }

            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Import PDF

    func processPDF(
        from url: URL
    ) async {

        guard !isBusy else {
            return
        }

        resetContent()

        isScanning = true
        status = "Reading PDF pages..."

        defer {

            isScanning = false
            status = ""
        }

        do {

            let result =
                try await PDFService.extractText(
                    from: url
                )

            try Task.checkCancellation()

            pdfFileName = result.fileName
            pdfPages = result.pages

            selectedPage = 0
            documentText = entirePDFText()

        } catch is CancellationError {

            return

        } catch {

            guard !Task.isCancelled else {
                return
            }

            errorMessage = error.localizedDescription
        }
    }

    // MARK: - PDF Page Selection

    func selectPDFPage(
        _ page: Int
    ) {

        guard !isBusy,
              page >= 0,
              page <= pdfPages.count,
              page != selectedPage else {
            return
        }

        clearConversation()

        selectedPage = page

        if page == 0 {

            documentText = entirePDFText()

        } else {

            documentText = pageText(
                at: page - 1
            )
        }
    }

    private func pageText(
        at index: Int
    ) -> String {

        guard pdfPages.indices.contains(index),
              !pdfPages[index].isEmpty else {
            return ""
        }

        return """
        [Page \(index + 1)]
        \(pdfPages[index])
        """
    }

    private func entirePDFText() -> String {

        pdfPages.indices
            .map { pageText(at: $0) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n\n")
    }

    // MARK: - Editable Text

    func updateDocumentText(
        _ text: String
    ) {

        guard !isBusy,
              !isFullPDF,
              text != documentText else {
            return
        }

        documentText = text

        // Previous answers may no longer be valid
        // after the source text has changed.

        speechService.stop()
        turns.removeAll()
        errorMessage = ""
    }

    // MARK: - Conversational Generation

    func generate(
        overview: Bool = false,
        speakAutomatically: Bool = false
    ) async {

        guard !isBusy else {
            return
        }

        checkAvailability()

        guard canAsk else {

            errorMessage = isAIAvailable
                ? "Select readable document text first."
                : aiStatus

            return
        }

        if overview && documentTooLong {

            errorMessage =
                "Select a shorter page to summarize."

            return
        }

        let originalQuestion = question
            .trimmingCharacters(
                in: .whitespacesAndNewlines
            )

        guard !originalQuestion.isEmpty else {

            errorMessage =
                "Enter or speak a question."

            return
        }

        guard originalQuestion.utf8.count <= 500 else {

            errorMessage =
                "Please ask a shorter question."

            return
        }

        speechService.stop()

        isGenerating = true
        errorMessage = ""

        defer {

            isGenerating = false
            status = ""
        }

        do {

            var resolvedQuestion = originalQuestion

            var contextTime = 0.0
            var retrievalTime = 0.0

            var context = documentText

            var retrievedSources: [RAGHit] = []

            // STEP 1:
            // Resolve references to earlier messages.

            if rememberContext &&
                !turns.isEmpty &&
                !overview {

                status =
                    "Understanding your follow-up..."

                let start =
                    ProcessInfo.processInfo.systemUptime

                resolvedQuestion =
                    try await conversationService
                        .resolveQuestion(
                            originalQuestion,
                            history: turns
                        )

                contextTime =
                    ProcessInfo.processInfo.systemUptime
                    - start
            }

            try Task.checkCancellation()

            // STEP 2:
            // Search the entire PDF using the
            // resolved standalone question.

            if isFullPDF && !overview {

                status = "Searching document..."

                let start =
                    ProcessInfo.processInfo.systemUptime

                retrievedSources =
                    try await ragService.retrieve(
                        pages: pdfPages,
                        question: resolvedQuestion
                    )

                retrievalTime =
                    ProcessInfo.processInfo.systemUptime
                    - start

                try Task.checkCancellation()

                guard !retrievedSources.isEmpty else {

                    errorMessage =
                        "No matching excerpts were retrieved. Try rephrasing your question."

                    return
                }

                context = retrievedSources
                    .map(\.contextText)
                    .joined(separator: "\n\n")
            }

            // STEP 3:
            // Generate a fresh grounded answer.

            status = "Generating answer..."

            var prompt = resolvedQuestion

            if !retrievedSources.isEmpty {

                prompt +=
                    "\nCite relevant page numbers in your answer."
            }

            let generationStart =
                ProcessInfo.processInfo.systemUptime

            let answer =
                try await aiService.generateAnswer(
                    question: prompt,
                    document: context
                )

            try Task.checkCancellation()

            let generationTime =
                ProcessInfo.processInfo.systemUptime
                - generationStart

            // STEP 4:
            // Store the successful conversation exchange.

            let turn = ConversationTurn(
                question: originalQuestion,
                resolvedQuestion: resolvedQuestion,
                answer: answer,
                sources: retrievedSources,
                contextTime: contextTime,
                retrievalTime: retrievalTime,
                generationTime: generationTime
            )

            turns.append(turn)

            if turns.count > maximumHistory {

                turns.removeFirst(
                    turns.count - maximumHistory
                )
            }

            question = ""

            // STEP 5:
            // Optional automatic spoken response.

            if speakAutomatically {

                speechService.speak(
                    text: answer
                )
            }

        } catch is CancellationError {

            return

        } catch {

            guard !Task.isCancelled else {
                return
            }

            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Speech Controls

    func readAnswer(
        _ text: String
    ) {

        speechService.speak(text: text)
    }

    func stopSpeaking() {

        speechService.stop()
    }

    // MARK: - Clipboard

    func copyAnswer(
        _ text: String
    ) {

        UIPasteboard.general.string = text
    }

    // MARK: - New Conversation

    func clearConversation() {

        guard !isBusy else {
            return
        }

        speechService.stop()

        turns.removeAll()

        question = ""
        errorMessage = ""
    }

    // MARK: - Clear Document

    func clearDocument() {

        guard !isBusy else {
            return
        }

        resetContent()
    }

    private func resetContent() {

        speechService.stop()

        turns.removeAll()

        // Discard the previous retrieval index.

        ragService = RAGService()

        selectedImage = nil
        pdfFileName = ""
        pdfPages = []
        selectedPage = 0

        documentText = ""
        question = ""
        errorMessage = ""
        status = ""
    }
}

