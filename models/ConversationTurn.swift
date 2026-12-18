
import Foundation

nonisolated struct ConversationTurn: Identifiable, Sendable {

    let id = UUID()

    let question: String
    let resolvedQuestion: String
    let answer: String

    let sources: [RAGHit]

    let contextTime: Double
    let retrievalTime: Double
    let generationTime: Double

    let createdAt = Date()

    var totalTime: Double {

        contextTime +
        retrievalTime +
        generationTime
    }

    var usedConversationContext: Bool {

        contextTime > 0
    }
}

