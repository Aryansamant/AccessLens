
import Foundation
import Observation
import UIKit
import Darwin

// MARK: - Device Measurements

@MainActor
enum BenchmarkResources {

    static func memoryMiB() -> Double? {

        var info = task_vm_info_data_t()

        var count = mach_msg_type_number_t(
            MemoryLayout<task_vm_info_data_t>.size /
            MemoryLayout<integer_t>.size
        )

        let result = withUnsafeMutablePointer(
            to: &info
        ) { pointer in

            pointer.withMemoryRebound(
                to: integer_t.self,
                capacity: Int(count)
            ) { reboundPointer in

                task_info(
                    mach_task_self_,
                    task_flavor_t(TASK_VM_INFO),
                    reboundPointer,
                    &count
                )
            }
        }

        guard result == KERN_SUCCESS else {
            return nil
        }

        return Double(info.phys_footprint) /
            (1024 * 1024)
    }

    static func thermalState() -> String {

        switch ProcessInfo.processInfo.thermalState {

        case .nominal:
            return "Nominal"

        case .fair:
            return "Fair"

        case .serious:
            return "Serious"

        case .critical:
            return "Critical"

        @unknown default:
            return "Unknown"
        }
    }

    static func milliseconds(
        since start: TimeInterval
    ) -> Double {

        (
            ProcessInfo.processInfo.systemUptime
            - start
        ) * 1000
    }

    static var deviceDescription: String {

        "\(UIDevice.current.model), iOS \(UIDevice.current.systemVersion)"
    }
}

// MARK: - CSV Export

@MainActor
enum BenchmarkCSV {

    static func number(
        _ value: Double?
    ) -> String {

        guard let value else {
            return ""
        }

        return String(
            format: "%.6f",
            locale: Locale(identifier: "en_US_POSIX"),
            value
        )
    }

    private static func escape(
        _ text: String
    ) -> String {

        var safeText = text

        // Prevent spreadsheet formula interpretation.

        if let first = safeText.first,
           "=+-@\t\r\n".contains(first) {

            safeText = "'" + safeText
        }

        return "\"" +
            safeText.replacingOccurrences(
                of: "\"",
                with: "\"\""
            ) +
            "\""
    }

    static func write(
        rows: [[String]],
        name: String
    ) throws -> URL {

        let csv = rows.map { row in

            row.map {
                escape($0)
            }
            .joined(separator: ",")

        }
        .joined(separator: "\n")

        let url = FileManager.default
            .temporaryDirectory
            .appendingPathComponent(
                "\(name)-\(UUID().uuidString).csv"
            )

        try csv.write(
            to: url,
            atomically: true,
            encoding: .utf8
        )

        return url
    }
}

// MARK: - Evaluation Service

@MainActor
@Observable
final class EvaluationService {

    private(set) var aiResults:
        [AIEvaluationResult] = []

    private(set) var ocrResults:
        [OCREvaluationResult] = []

    private(set) var isRunning = false
    private(set) var status = "Ready"

    private(set) var progress = 0.0

    private let aiService = AIService()

    private let conversationService =
        ConversationService()

    // MARK: - Synthetic Document Dataset

    private let pages: [String] = [

        """
        Project Aurora is an experimental accessibility
        application. The project began in January 2026.
        It was completed in November 2026 by four engineers.
        """,

        """
        Object recognition evaluation:
        The object detection system achieved 94 percent
        accuracy during the controlled experiment.
        The average detection latency was 48 milliseconds.
        """,

        """
        Optical character recognition evaluation:
        The OCR system achieved 97 percent accuracy
        when tested on printed English documents.
        """,

        """
        Financial report:
        The total development budget was 12000 dollars.
        Hardware expenses were 4000 dollars.
        """,

        """
        Software and testing expenses:
        Software development cost 5000 dollars.
        Testing activities cost 3000 dollars.
        """,

        """
        Experimental limitations:
        Object recognition accuracy decreased in
        low-light environments. Occluded objects
        were also more difficult to recognize.
        """,

        """
        Future research:
        The team plans to improve real-time object tracking
        and add multilingual voice assistance.
        """,

        """
        Privacy architecture:
        Document text is processed locally on supported
        devices. The experimental application does not
        require an external language model API.
        """,

        """
        Testing environment:
        Printed documents were photographed indoors
        using controlled lighting and a fixed camera setup.
        """,

        """
        User interface:
        The application provides three primary features:
        live vision, text reading and document intelligence.
        """
    ]

    // MARK: - Ground-Truth Questions

    private var testCases: [EvaluationCase] {

        let referenceHistory = ConversationTurn(
            question:
                "What is the object recognition accuracy?",
            resolvedQuestion:
                "What is the object recognition accuracy?",
            answer:
                "The object recognition accuracy is 94 percent.",
            sources: [],
            contextTime: 0,
            retrievalTime: 0,
            generationTime: 0
        )

        return [

            EvaluationCase(
                id: "RAG-01",
                question:
                    "When was Project Aurora completed?",
                expectedAnswer:
                    "November 2026.",
                relevantPages: [1]
            ),

            EvaluationCase(
                id: "RAG-02",
                question:
                    "What was the object detection accuracy?",
                expectedAnswer:
                    "94 percent.",
                relevantPages: [2]
            ),

            EvaluationCase(
                id: "RAG-03",
                question:
                    "What accuracy did OCR achieve?",
                expectedAnswer:
                    "97 percent.",
                relevantPages: [3]
            ),

            EvaluationCase(
                id: "RAG-04",
                question:
                    "What were the total budget and testing expenses?",
                expectedAnswer:
                    "12000 dollars total and 3000 dollars for testing.",
                relevantPages: [4, 5]
            ),

            EvaluationCase(
                id: "RAG-05",
                question:
                    "What were the experimental limitations?",
                expectedAnswer:
                    "Low-light conditions and occluded objects.",
                relevantPages: [6]
            ),

            EvaluationCase(
                id: "RAG-06",
                question:
                    "What improvements are planned for future research?",
                expectedAnswer:
                    "Improved real-time tracking and multilingual voice assistance.",
                relevantPages: [7]
            ),

            EvaluationCase(
                id: "CHAT-01",
                question:
                    "And how long does that process take on average?",
                expectedAnswer:
                    "Object detection takes an average of 48 milliseconds.",
                relevantPages: [2],
                history: [referenceHistory]
            ),

            EvaluationCase(
                id: "RAG-07",
                question:
                    "What is the project leader's name?",
                expectedAnswer:
                    "Information not provided in the document.",
                relevantPages: []
            ),

            EvaluationCase(
                id: "RAG-08",
                question:
                    "What is the exact office address of the research team?",
                expectedAnswer:
                    "Information not provided in the document.",
                relevantPages: []
            )
        ]
    }

    // MARK: - Run AI Benchmark

    func runAI() async {

        guard !isRunning else {
            return
        }

        guard aiService.isAvailable else {

            status = aiService.statusMessage
            return
        }

        isRunning = true
        progress = 0
        aiResults.removeAll()

        defer {
            isRunning = false
        }

        // A fresh index for each benchmark run.

        let rag = RAGService()
        let cases = testCases

        for (index, test) in cases.enumerated() {

            guard !Task.isCancelled else {

                status = "AI benchmark cancelled"
                return
            }

            status =
                "Evaluating \(test.id) (\(index + 1)/\(cases.count))"

            var row = AIEvaluationResult(
                test: test
            )

            row.memoryBefore =
                BenchmarkResources.memoryMiB()

            do {

                var question = test.question

                // Controlled follow-up question test.

                if !test.history.isEmpty {

                    let start =
                        ProcessInfo.processInfo.systemUptime

                    question =
                        try await conversationService
                            .resolveQuestion(
                                question,
                                history: test.history
                            )

                    row.contextMS =
                        BenchmarkResources.milliseconds(
                            since: start
                        )
                }

                row.resolvedQuestion = question

                try Task.checkCancellation()

                // Retrieve document evidence.

                let retrievalStart =
                    ProcessInfo.processInfo.systemUptime

                let hits = try await rag.retrieve(
                    pages: pages,
                    question: question
                )

                row.retrievalMS =
                    BenchmarkResources.milliseconds(
                        since: retrievalStart
                    )

                // Preserve ranked unique page numbers.

                for hit in hits {

                    if !row.retrievedPages.contains(
                        hit.page
                    ) {

                        row.retrievedPages.append(
                            hit.page
                        )
                    }
                }

                try Task.checkCancellation()

                if hits.isEmpty {

                    row.answer =
                        "No matching excerpts were retrieved."

                } else {

                    let context = hits
                        .map(\.contextText)
                        .joined(separator: "\n\n")

                    let prompt =
                        question +
                        "\nCite relevant page numbers in your answer."

                    let generationStart =
                        ProcessInfo.processInfo.systemUptime

                    row.answer =
                        try await aiService.generateAnswer(
                            question: prompt,
                            document: context
                        )

                    row.generationMS =
                        BenchmarkResources.milliseconds(
                            since: generationStart
                        )
                }

            } catch {

                if Task.isCancelled {

                    status = "AI benchmark cancelled"
                    return
                }

                row.error = error.localizedDescription
            }

            guard !Task.isCancelled else {

                status = "AI benchmark cancelled"
                return
            }

            row.memoryAfter =
                BenchmarkResources.memoryMiB()

            row.thermalState =
                BenchmarkResources.thermalState()

            aiResults.append(row)

            progress =
                Double(index + 1) /
                Double(cases.count)

            await Task.yield()
        }

        status =
            "AI benchmark finished. Review the answers."
    }

    // MARK: - Manual Answer Grading

    func grade(
        id: String,
        as grade: AnswerGrade
    ) {

        guard !isRunning,
              let index = aiResults.firstIndex(
                where: {
                    $0.id == id
                }
              ),
              aiResults[index].error.isEmpty else {
            return
        }

        aiResults[index].grade = grade
    }

    // MARK: - Generate Synthetic OCR Images

    private func makeOCRImage(
        text: String,
        fontSize: CGFloat,
        lowContrast: Bool
    ) -> Data? {

        let size = CGSize(
            width: 1200,
            height: 360
        )

        let format =
            UIGraphicsImageRendererFormat()

        format.scale = 1
        format.opaque = true

        let renderer = UIGraphicsImageRenderer(
            size: size,
            format: format
        )

        let image = renderer.image { context in

            UIColor.white.setFill()

            context.fill(
                CGRect(
                    origin: .zero,
                    size: size
                )
            )

            let color: UIColor = lowContrast

                ? UIColor(
                    white: 0.60,
                    alpha: 1
                )

                : .black

            let attributes:
                [NSAttributedString.Key: Any] = [

                .font:
                    UIFont.systemFont(
                        ofSize: fontSize
                    ),

                .foregroundColor:
                    color
            ]

            (text as NSString).draw(
                in: CGRect(
                    x: 40,
                    y: 35,
                    width: 1120,
                    height: 290
                ),
                withAttributes: attributes
            )
        }

        return image.pngData()
    }

    // MARK: - OCR Benchmark

    func runOCR() async {

        guard !isRunning else {
            return
        }

        isRunning = true
        progress = 0
        ocrResults.removeAll()

        defer {
            isRunning = false
        }

        let tests: [
            (
                id: String,
                text: String,
                font: CGFloat,
                lowContrast: Bool
            )
        ] = [

            (
                "OCR-01-Large",
                "AccessLens reads printed documents.\nThe submission deadline is December 20, 2026.",
                42,
                false
            ),

            (
                "OCR-02-Small",
                "Project Aurora achieved 94 percent accuracy.\nThe total budget was 12000 dollars.",
                18,
                false
            ),

            (
                "OCR-03-LowContrast",
                "Local processing improves privacy.\nTesting expenses were 3000 dollars.",
                24,
                true
            )
        ]

        for (index, test) in tests.enumerated() {

            guard !Task.isCancelled else {

                status = "OCR benchmark cancelled"
                return
            }

            status = "Evaluating \(test.id)"

            var row = OCREvaluationResult(
                id: test.id,
                expected: test.text
            )

            row.memoryBefore =
                BenchmarkResources.memoryMiB()

            do {

                guard let data = makeOCRImage(
                    text: test.text,
                    fontSize: test.font,
                    lowContrast: test.lowContrast
                ) else {

                    throw AIError.message(
                        "Unable to create OCR test image."
                    )
                }

                let start =
                    ProcessInfo.processInfo.systemUptime

                row.recognized =
                    try await OCRService.recognizeText(
                        from: data
                    )

                row.latencyMS =
                    BenchmarkResources.milliseconds(
                        since: start
                    )

                row.characterErrorRate =
                    EvaluationMetrics.characterErrorRate(
                        expected: row.expected,
                        recognized: row.recognized
                    )

            } catch {

                if Task.isCancelled {

                    status = "OCR benchmark cancelled"
                    return
                }

                row.error = error.localizedDescription
            }

            guard !Task.isCancelled else {

                status = "OCR benchmark cancelled"
                return
            }

            row.memoryAfter =
                BenchmarkResources.memoryMiB()

            row.thermalState =
                BenchmarkResources.thermalState()

            ocrResults.append(row)

            progress =
                Double(index + 1) /
                Double(tests.count)

            await Task.yield()
        }

        status = "OCR benchmark finished"
    }

    // MARK: - Aggregate Results

    var reviewedResults: [AIEvaluationResult] {

        aiResults.filter {

            $0.error.isEmpty &&
            $0.grade != .unreviewed
        }
    }

    var answerAccuracy: Double? {

        guard !reviewedResults.isEmpty else {
            return nil
        }

        return Double(
            reviewedResults.filter {
                $0.grade == .correct
            }.count
        ) / Double(reviewedResults.count)
    }

    var unsupportedRate: Double? {

        guard !reviewedResults.isEmpty else {
            return nil
        }

        return Double(
            reviewedResults.filter {
                $0.grade == .unsupported
            }.count
        ) / Double(reviewedResults.count)
    }

    var meanPrecision: Double? {

        EvaluationMetrics.mean(
            aiResults.compactMap(\.precision)
        )
    }

    var meanRecall: Double? {

        EvaluationMetrics.mean(
            aiResults.compactMap(\.recall)
        )
    }

    var meanReciprocalRank: Double? {

        EvaluationMetrics.mean(
            aiResults.compactMap(\.reciprocalRank)
        )
    }

    var meanRetrievalMS: Double? {

        EvaluationMetrics.mean(
            aiResults.compactMap(\.retrievalMS)
        )
    }

    var meanContextMS: Double? {

        EvaluationMetrics.mean(
            aiResults.compactMap(\.contextMS)
        )
    }

    var meanGenerationMS: Double? {

        EvaluationMetrics.mean(
            aiResults.compactMap(\.generationMS)
        )
    }

    var p95GenerationMS: Double? {

        EvaluationMetrics.percentile(
            aiResults.compactMap(\.generationMS),
            0.95
        )
    }

    var meanOCRLatencyMS: Double? {

        EvaluationMetrics.mean(
            ocrResults.compactMap(\.latencyMS)
        )
    }

    var meanCER: Double? {

        EvaluationMetrics.mean(
            ocrResults.compactMap(
                \.characterErrorRate
            )
        )
    }

    // MARK: - CSV Export

    func exportResults() throws -> URL {

        let device = BenchmarkResources.deviceDescription

        var rows: [[String]] = [[

            "dataset",
            "device",
            "timestamp",
            "test_id",
            "question",
            "resolved_question",
            "expected_answer",
            "actual_answer",
            "expected_pages",
            "retrieved_pages",
            "precision",
            "recall_at_5",
            "reciprocal_rank",
            "context_ms",
            "retrieval_ms",
            "generation_ms",
            "ocr_ms",
            "character_error_rate",
            "memory_before_mib",
            "memory_after_mib",
            "thermal_state",
            "grade",
            "error"
        ]]

        for result in aiResults {

            rows.append([

                "aurora-rag-v1",
                device,
                result.timestamp.ISO8601Format(),
                result.id,
                result.test.question,
                result.resolvedQuestion,
                result.test.expectedAnswer,
                result.answer,

                result.test.relevantPages
                    .map { String($0) }
                    .joined(separator: ";"),

                result.retrievedPages
                    .map { String($0) }
                    .joined(separator: ";"),

                BenchmarkCSV.number(result.precision),
                BenchmarkCSV.number(result.recall),
                BenchmarkCSV.number(result.reciprocalRank),

                BenchmarkCSV.number(result.contextMS),
                BenchmarkCSV.number(result.retrievalMS),
                BenchmarkCSV.number(result.generationMS),

                "",
                "",

                BenchmarkCSV.number(result.memoryBefore),
                BenchmarkCSV.number(result.memoryAfter),

                result.thermalState,
                result.grade.rawValue,
                result.error
            ])
        }

        for result in ocrResults {

            rows.append([

                "synthetic-ocr-v1",
                device,
                result.timestamp.ISO8601Format(),
                result.id,

                "",
                "",

                result.expected,
                result.recognized,

                "",
                "",
                "",
                "",
                "",
                "",
                "",
                "",

                BenchmarkCSV.number(result.latencyMS),

                BenchmarkCSV.number(
                    result.characterErrorRate
                ),

                BenchmarkCSV.number(result.memoryBefore),
                BenchmarkCSV.number(result.memoryAfter),

                result.thermalState,
                "",
                result.error
            ])
        }

        return try BenchmarkCSV.write(
            rows: rows,
            name: "AccessLens-Evaluation"
        )
    }
}

