
import Foundation
import NaturalLanguage

nonisolated struct RAGHit: Identifiable, Sendable {

    let id: Int
    let page: Int
    let text: String
    let score: Double

    var contextText: String {
        "[Page \(page), excerpt \(id)]\n\(text)"
    }
}

actor RAGService {

    private struct Chunk {
        let id: Int
        let page: Int
        let text: String
        let frequencies: [String: Int]
        let length: Int
        let vector: [Double]?
    }

    private var cachedPages: [String] = []
    private var chunks: [Chunk] = []

    private let stopWords: Set<String> = [
        "a", "an", "the", "is", "are", "was",
        "were", "of", "in", "on", "to", "and",
        "for", "with", "what", "which", "how",
        "does", "do", "did", "this", "that",
        "it", "be", "please", "tell", "me",
        "about", "from", "by", "can"
    ]

    private lazy var embedding =
        NLEmbedding.sentenceEmbedding(for: .english)

    // MARK: - Tokenization

    private func tokenize(_ text: String) -> [String] {

        text.lowercased()
            .split {
                !$0.isLetter && !$0.isNumber
            }
            .map(String.init)
            .filter {
                !stopWords.contains($0)
            }
    }

    // MARK: - Overlapping Text Chunks

    private func splitText(_ text: String) -> [String] {

        let characters = Array(text)

        guard !characters.isEmpty else {
            return []
        }

        let chunkSize = 850
        let overlap = 100

        var result: [String] = []
        var start = 0

        while start < characters.count {

            var end = min(
                start + chunkSize,
                characters.count
            )

            if end < characters.count {

                let lower = max(
                    start + 1,
                    end - 100
                )

                if let boundary =
                    (lower..<end).last(where: {
                        characters[$0].isWhitespace
                    }) {

                    end = boundary + 1
                }
            }

            let chunk = String(
                characters[start..<end]
            )
            .trimmingCharacters(
                in: .whitespacesAndNewlines
            )

            if !chunk.isEmpty {
                result.append(chunk)
            }

            if end == characters.count {
                break
            }

            start = max(start + 1, end - overlap)
        }

        return result
    }

    // MARK: - Build Local Index

    private func prepare(
        pages: [String]
    ) throws {

        if pages == cachedPages && !chunks.isEmpty {
            return
        }

        var newChunks: [Chunk] = []

        for (pageIndex, pageText) in pages.enumerated() {

            try Task.checkCancellation()

            for text in splitText(pageText) {

                try Task.checkCancellation()

                let tokens = tokenize(text)

                var frequencies: [String: Int] = [:]

                for token in tokens {
                    frequencies[token, default: 0] += 1
                }

                let vector = embedding?.vector(for: text)

                newChunks.append(
                    Chunk(
                        id: newChunks.count + 1,
                        page: pageIndex + 1,
                        text: text,
                        frequencies: frequencies,
                        length: max(tokens.count, 1),
                        vector: vector
                    )
                )
            }
        }

        try Task.checkCancellation()

        cachedPages = pages
        chunks = newChunks
    }

    // MARK: - Cosine Similarity

    private func cosineSimilarity(
        _ a: [Double],
        _ b: [Double]
    ) -> Double {

        guard a.count == b.count,
              !a.isEmpty else {
            return 0
        }

        var dot = 0.0
        var normA = 0.0
        var normB = 0.0

        for index in a.indices {
            dot += a[index] * b[index]
            normA += a[index] * a[index]
            normB += b[index] * b[index]
        }

        guard normA > 0, normB > 0 else {
            return 0
        }

        return dot / (sqrt(normA) * sqrt(normB))
    }

    // MARK: - Hybrid Retrieval

    func retrieve(
        pages: [String],
        question: String
    ) throws -> [RAGHit] {

        try prepare(pages: pages)

        guard !chunks.isEmpty else {
            return []
        }

        let queryTokens = Set(tokenize(question))
        let queryVector = embedding?.vector(for: question)

        let count = Double(chunks.count)

        let averageLength = max(
            Double(
                chunks.reduce(0) { $0 + $1.length }
            ) / count,
            1
        )

        var documentFrequencies: [String: Int] = [:]

        for token in queryTokens {

            documentFrequencies[token] = chunks.filter {
                $0.frequencies[token] != nil
            }.count
        }

        let k1 = 1.2
        let b = 0.75

        var ranked: [RAGHit] = []

        for chunk in chunks {

            try Task.checkCancellation()

            var bm25 = 0.0

            for token in queryTokens {

                let tf = Double(
                    chunk.frequencies[token, default: 0]
                )

                guard tf > 0 else {
                    continue
                }

                let df = Double(
                    documentFrequencies[token, default: 0]
                )

                let idf = log(
                    1 + (count - df + 0.5) / (df + 0.5)
                )

                let denominator = tf + k1 * (
                    1 - b +
                    b * Double(chunk.length) / averageLength
                )

                bm25 += idf * (
                    tf * (k1 + 1) / denominator
                )
            }

            let keywordScore = bm25 / (bm25 + 3)

            var semanticScore = 0.0

            if let queryVector,
               let chunkVector = chunk.vector {

                semanticScore = max(
                    0,
                    cosineSimilarity(
                        queryVector,
                        chunkVector
                    )
                )
            }

            guard bm25 > 0 || semanticScore >= 0.30 else {
                continue
            }

            let score =
                0.65 * keywordScore +
                0.35 * semanticScore

            ranked.append(
                RAGHit(
                    id: chunk.id,
                    page: chunk.page,
                    text: chunk.text,
                    score: score
                )
            )
        }

        ranked.sort {

            if $0.score == $1.score {
                return $0.id < $1.id
            }

            return $0.score > $1.score
        }

        // Keep the LLM prompt within our existing budget.

        var selected: [RAGHit] = []
        var usedBytes = 0

        for hit in ranked {

            let bytes = hit.contextText.utf8.count + 2

            guard usedBytes + bytes <= 5000 else {
                continue
            }

            selected.append(hit)
            usedBytes += bytes

            if selected.count == 5 {
                break
            }
        }

        return selected
    }

    func clear() {
        cachedPages = []
        chunks = []
    }
}

