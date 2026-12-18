
import Foundation

// MARK: - Ground Truth

nonisolated struct EvaluationCase: Identifiable, Sendable {

    let id: String
    let question: String
    let expectedAnswer: String
    let relevantPages: [Int]

    var history: [ConversationTurn] = []
}

// MARK: - Human Answer Assessment

nonisolated enum AnswerGrade:
    String, CaseIterable, Sendable {

    case unreviewed = "Not reviewed"
    case correct = "Correct and grounded"
    case incorrect = "Incorrect or incomplete"
    case unsupported = "Unsupported claim"
}

// MARK: - AI Evaluation Result

nonisolated struct AIEvaluationResult:
    Identifiable, Sendable {

    let test: EvaluationCase

    var id: String {
        test.id
    }

    var resolvedQuestion = ""
    var answer = ""
    var retrievedPages: [Int] = []

    var contextMS: Double?
    var retrievalMS: Double?
    var generationMS: Double?

    var memoryBefore: Double?
    var memoryAfter: Double?

    var thermalState = ""
    var error = ""

    var grade: AnswerGrade = .unreviewed

    let timestamp = Date()

    // Precision over the unique returned pages.

    var precision: Double? {

        guard retrievalMS != nil,
              !test.relevantPages.isEmpty else {
            return nil
        }

        let retrieved = Set(retrievedPages)
        let relevant = Set(test.relevantPages)

        guard !retrieved.isEmpty else {
            return 0
        }

        return Double(
            retrieved.intersection(relevant).count
        ) / Double(retrieved.count)
    }

    // Recall within the returned top-five excerpts.

    var recall: Double? {

        guard retrievalMS != nil,
              !test.relevantPages.isEmpty else {
            return nil
        }

        let retrieved = Set(retrievedPages)
        let relevant = Set(test.relevantPages)

        return Double(
            retrieved.intersection(relevant).count
        ) / Double(relevant.count)
    }

    // Reciprocal rank of the first relevant page.

    var reciprocalRank: Double? {

        guard retrievalMS != nil,
              !test.relevantPages.isEmpty else {
            return nil
        }

        guard let index = retrievedPages.firstIndex(
            where: {
                test.relevantPages.contains($0)
            }
        ) else {
            return 0
        }

        return 1.0 / Double(index + 1)
    }
}

// MARK: - OCR Evaluation Result

nonisolated struct OCREvaluationResult:
    Identifiable, Sendable {

    let id: String
    let expected: String

    var recognized = ""

    var latencyMS: Double?
    var characterErrorRate: Double?

    var memoryBefore: Double?
    var memoryAfter: Double?

    var thermalState = ""
    var error = ""

    let timestamp = Date()
}

// MARK: - Camera Sample

nonisolated struct CameraEvaluationSample:
    Identifiable, Sendable {

    let id: Int

    let latencyMS: Double
    let elapsedSeconds: Double
    let detectionCount: Int
}

// MARK: - Statistics

nonisolated enum EvaluationMetrics {

    static func mean(
        _ values: [Double]
    ) -> Double? {

        guard !values.isEmpty else {
            return nil
        }

        return values.reduce(0, +) /
            Double(values.count)
    }

    static func percentile(
        _ values: [Double],
        _ p: Double
    ) -> Double? {

        guard !values.isEmpty,
              p >= 0,
              p <= 1 else {
            return nil
        }

        let sorted = values.sorted()

        let index = max(
            0,
            Int(
                ceil(p * Double(sorted.count))
            ) - 1
        )

        return sorted[index]
    }

    // Normalize case and whitespace.

    static func normalize(
        _ text: String
    ) -> String {

        text.lowercased()
            .split(whereSeparator: {
                $0.isWhitespace
            })
            .joined(separator: " ")
    }

    // MARK: - Levenshtein Edit Distance

    static func editDistance(
        _ first: String,
        _ second: String
    ) -> Int {

        let a = Array(first)
        let b = Array(second)

        var previous = Array(0...b.count)

        for (i, charA) in a.enumerated() {

            var current = Array(
                repeating: 0,
                count: b.count + 1
            )

            current[0] = i + 1

            for (j, charB) in b.enumerated() {

                let substitutionCost =
                    charA == charB ? 0 : 1

                current[j + 1] = min(
                    previous[j + 1] + 1,
                    current[j] + 1,
                    previous[j] + substitutionCost
                )
            }

            previous = current
        }

        return previous[b.count]
    }

    // MARK: - Character Error Rate

    static func characterErrorRate(
        expected: String,
        recognized: String
    ) -> Double? {

        let reference = normalize(expected)
        let output = normalize(recognized)

        guard !reference.isEmpty else {
            return nil
        }

        return Double(
            editDistance(reference, output)
        ) / Double(reference.count)
    }
}

