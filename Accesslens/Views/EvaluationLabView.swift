
import SwiftUI
import Foundation

struct EvaluationLabView: View {

    @State private var lab = EvaluationService()

    @State private var operation:
        Task<Void, Never>?

    @State private var exportURL: URL?
    @State private var exportError = ""

    @Environment(\.scenePhase)
    private var scenePhase

    private var busy: Bool {

        lab.isRunning || operation != nil
    }

    private let columns = [

        GridItem(
            .adaptive(minimum: 145),
            spacing: 12
        )
    ]

    var body: some View {

        ScrollView {

            VStack(alignment: .leading, spacing: 24) {

                header

                deviceSection

                benchmarkControls

                if lab.isRunning {

                    ProgressView(value: lab.progress)
                        .tint(.blue)

                    Text(lab.status)
                        .font(.subheadline)

                    Button("Cancel Benchmark") {

                        operation?.cancel()
                    }
                    .buttonStyle(.bordered)
                }

                if !lab.aiResults.isEmpty {

                    aiDashboard
                    answerReview
                }

                if !lab.ocrResults.isEmpty {

                    ocrDashboard
                    ocrDetails
                }

                exportSection

                methodologySection
            }
            .padding(20)
        }
        .navigationTitle("Evaluation Lab")
        .navigationBarTitleDisplayMode(.inline)

        .onDisappear {

            operation?.cancel()
        }

        .onChange(of: scenePhase) { _, phase in

            if phase != .active {

                operation?.cancel()
            }
        }
    }

    // MARK: - Header

    private var header: some View {

        VStack(alignment: .leading, spacing: 10) {

            Image(
                systemName:
                    "chart.bar.xaxis"
            )
            .font(.system(size: 48))
            .foregroundStyle(.blue)
            .accessibilityHidden(true)

            Text("AI Evaluation Lab")
                .font(.largeTitle.bold())
                .accessibilityAddTraits(.isHeader)

            Text(
                "Measure the quality and performance of AccessLens using reproducible test cases."
            )
            .font(.subheadline)
            .foregroundStyle(.secondary)
        }
    }

    // MARK: - Device Information

    private var deviceSection: some View {

        VStack(alignment: .leading, spacing: 10) {

            Label(
                "Device Information",
                systemImage: "iphone"
            )
            .font(.headline)

            Text(
                BenchmarkResources.deviceDescription
            )

            Text(
                "Thermal state: \(BenchmarkResources.thermalState())"
            )

            Text(
                "All benchmark results are collected locally."
            )
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(18)
        .frame(
            maxWidth: .infinity,
            alignment: .leading
        )
        .background(
            .regularMaterial,
            in: RoundedRectangle(
                cornerRadius: 20
            )
        )
    }

    // MARK: - Benchmark Controls

    private var benchmarkControls: some View {

        VStack(alignment: .leading, spacing: 12) {

            Text("Run Experiments")
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)

            Button {

                startBenchmark(ocr: false)

            } label: {

                Label(
                    "Run RAG & AI Benchmarks",
                    systemImage: "brain"
                )
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(12)
            }
            .buttonStyle(.borderedProminent)
            .tint(.purple)
            .disabled(busy)

            Button {

                startBenchmark(ocr: true)

            } label: {

                Label(
                    "Run OCR Benchmarks",
                    systemImage: "text.viewfinder"
                )
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(12)
            }
            .buttonStyle(.borderedProminent)
            .tint(.blue)
            .disabled(busy)

            NavigationLink {

                CameraBenchmarkView()

            } label: {

                Label(
                    "Live Camera Benchmark",
                    systemImage: "video.fill"
                )
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(12)
            }
            .buttonStyle(.borderedProminent)
            .tint(.teal)
            .disabled(busy)

            Text(lab.status)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - AI Dashboard

    private var aiDashboard: some View {

        VStack(alignment: .leading, spacing: 14) {

            Text("AI Quality & Performance")
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)

            LazyVGrid(
                columns: columns,
                spacing: 12
            ) {

                metric(
                    "Answer Accuracy",
                    value: percent(lab.answerAccuracy),
                    color: .green
                )

                metric(
                    "Unsupported Answers",
                    value: percent(lab.unsupportedRate),
                    color: .orange
                )

                metric(
                    "Page Precision",
                    value: percent(lab.meanPrecision),
                    color: .blue
                )

                metric(
                    "Recall@5",
                    value: percent(lab.meanRecall),
                    color: .teal
                )

                metric(
                    "MRR",
                    value: format(
                        lab.meanReciprocalRank
                    ),
                    color: .purple
                )

                metric(
                    "Context Resolution",
                    value: milliseconds(
                        lab.meanContextMS
                    ),
                    color: .indigo
                )

                metric(
                    "Mean Retrieval",
                    value: milliseconds(
                        lab.meanRetrievalMS
                    ),
                    color: .blue
                )

                metric(
                    "Mean Generation",
                    value: seconds(
                        lab.meanGenerationMS
                    ),
                    color: .purple
                )

                metric(
                    "P95 Generation",
                    value: seconds(
                        lab.p95GenerationMS
                    ),
                    color: .purple
                )

                metric(
                    "Sampled Memory",
                    value: memory(
                        lab.aiResults
                            .compactMap(
                                \.memoryAfter
                            )
                            .max()
                    ),
                    color: .orange
                )
            }

            Text(
                "\(lab.reviewedResults.count) of \(lab.aiResults.count) AI tests reviewed."
            )
            .font(.footnote)
            .foregroundStyle(.secondary)

            let failures = lab.aiResults.filter {
                !$0.error.isEmpty
            }.count

            Text(
                "Execution errors: \(failures)"
            )
            .font(.footnote)
            .foregroundStyle(.secondary)

            Text(
                "Answer metrics exclude unreviewed tests and execution errors. Retrieval metrics exclude questions with no reference evidence."
            )
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }

    // MARK: - Answer Review

    private var answerReview: some View {

        VStack(alignment: .leading, spacing: 14) {

            Text("Ground-Truth Review")
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)

            Text(
                "Compare the actual answer with the reference. Mark any unsupported factual claim as Unsupported Claim."
            )
            .font(.subheadline)
            .foregroundStyle(.secondary)

            ForEach(lab.aiResults) { result in

                DisclosureGroup {

                    VStack(alignment: .leading, spacing: 12) {

                        Text("Question")
                            .font(.caption.bold())

                        Text(result.test.question)

                        if !result.test.history.isEmpty {

                            Text("Resolved Question")
                                .font(.caption.bold())

                            Text(result.resolvedQuestion)
                        }

                        Divider()

                        Text("Expected Answer")
                            .font(.caption.bold())
                            .foregroundStyle(.green)

                        Text(
                            result.test.expectedAnswer
                        )
                        .textSelection(.enabled)

                        Text("Actual Answer")
                            .font(.caption.bold())
                            .foregroundStyle(.purple)

                        Text(result.answer)
                            .textSelection(.enabled)

                        Divider()

                        Text(
                            "Expected pages: \(pageList(result.test.relevantPages))"
                        )

                        Text(
                            "Retrieved pages: \(pageList(result.retrievedPages))"
                        )

                        if let precision =
                            result.precision {

                            Text(
                                "Precision: \(percent(precision))"
                            )
                        }

                        if let recall = result.recall {

                            Text(
                                "Recall: \(percent(recall))"
                            )
                        }

                        Text(
                            "Retrieval: \(milliseconds(result.retrievalMS))"
                        )

                        Text(
                            "Generation: \(seconds(result.generationMS))"
                        )

                        if !result.error.isEmpty {

                            Text(result.error)
                                .foregroundStyle(.red)

                        } else {

                            Picker(
                                "Answer assessment",
                                selection: Binding(
                                    get: {

                                        lab.aiResults
                                            .first {
                                                $0.id == result.id
                                            }?
                                            .grade
                                            ?? .unreviewed
                                    },
                                    set: { grade in

                                        exportURL = nil

                                        lab.grade(
                                            id: result.id,
                                            as: grade
                                        )
                                    }
                                )
                            ) {

                                ForEach(
                                    AnswerGrade.allCases,
                                    id: \.self
                                ) { grade in

                                    Text(grade.rawValue)
                                        .tag(grade)
                                }
                            }
                            .pickerStyle(.menu)
                            .disabled(busy)
                        }
                    }
                    .font(.subheadline)
                    .padding(.vertical, 12)

                } label: {

                    VStack(
                        alignment: .leading,
                        spacing: 5
                    ) {

                        Text(
                            "\(result.id): \(result.test.question)"
                        )
                        .font(.headline)

                        Text(
                            result.error.isEmpty
                            ? result.grade.rawValue
                            : "Execution failed"
                        )
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                }
                .padding(16)
                .background(
                    .regularMaterial,
                    in: RoundedRectangle(
                        cornerRadius: 18
                    )
                )
            }
        }
    }

    // MARK: - OCR Dashboard

    private var ocrDashboard: some View {

        VStack(alignment: .leading, spacing: 14) {

            Text("OCR Performance")
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)

            LazyVGrid(
                columns: columns,
                spacing: 12
            ) {

                metric(
                    "Mean Character Error",
                    value: percent(lab.meanCER),
                    color: .orange
                )

                metric(
                    "Mean OCR Latency",
                    value: milliseconds(
                        lab.meanOCRLatencyMS
                    ),
                    color: .blue
                )
            }

            Text(
                "Synthetic printed text. Case and whitespace are normalized."
            )
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }

    private var ocrDetails: some View {

        VStack(alignment: .leading, spacing: 12) {

            ForEach(lab.ocrResults) { result in

                DisclosureGroup(result.id) {

                    VStack(alignment: .leading, spacing: 12) {

                        Text("Reference")
                            .font(.caption.bold())

                        Text(result.expected)

                        Text("Recognized Text")
                            .font(.caption.bold())

                        Text(result.recognized)
                            .textSelection(.enabled)

                        Divider()

                        Text(
                            "CER: \(percent(result.characterErrorRate))"
                        )

                        Text(
                            "Latency: \(milliseconds(result.latencyMS))"
                        )

                        if !result.error.isEmpty {

                            Text(result.error)
                                .foregroundStyle(.red)
                        }
                    }
                    .font(.subheadline)
                    .padding(.vertical, 12)
                }
                .padding(16)
                .background(
                    .regularMaterial,
                    in: RoundedRectangle(
                        cornerRadius: 18
                    )
                )
            }
        }
    }

    // MARK: - Export

    private var exportSection: some View {

        VStack(alignment: .leading, spacing: 14) {

            Text("Export Experiment Results")
                .font(.title2.bold())

            Button {

                do {

                    exportURL =
                        try lab.exportResults()

                    exportError = ""

                } catch {

                    exportError =
                        error.localizedDescription
                }

            } label: {

                Label(
                    "Prepare CSV Report",
                    systemImage: "tablecells"
                )
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(
                busy ||
                (
                    lab.aiResults.isEmpty &&
                    lab.ocrResults.isEmpty
                )
            )

            if let exportURL {

                ShareLink(item: exportURL) {

                    Label(
                        "Share or Save CSV",
                        systemImage: "square.and.arrow.up"
                    )
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }

            if !exportError.isEmpty {

                Text(exportError)
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
        }
        .padding(18)
        .background(
            .thinMaterial,
            in: RoundedRectangle(
                cornerRadius: 20
            )
        )
    }

    // MARK: - Methodology

    private var methodologySection: some View {

        VStack(alignment: .leading, spacing: 8) {

            Label(
                "Benchmark Methodology",
                systemImage: "info.circle"
            )
            .font(.headline)

            Text(
                "Tests use a fictional reference corpus and controlled synthetic OCR images. Results are not general-purpose accuracy claims."
            )

            Text(
                "The first RAG query includes index construction. Memory measurements are process-level snapshots, not total device or model-service memory."
            )

            Text(
                "Unsupported-answer rate is based on human review, not automatic hallucination detection."
            )
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
    }

    // MARK: - Metric Card

    private func metric(
        _ title: String,
        value: String,
        color: Color
    ) -> some View {

        VStack(alignment: .leading, spacing: 8) {

            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)

            Text(value)
                .font(.title2.bold())
                .monospacedDigit()
                .foregroundStyle(color)
        }
        .padding(16)
        .frame(
            maxWidth: .infinity,
            minHeight: 95,
            alignment: .leading
        )
        .background(
            color.opacity(0.08),
            in: RoundedRectangle(
                cornerRadius: 18
            )
        )
        .accessibilityElement(children: .combine)
    }

    // MARK: - Formatting

    private func percent(
        _ value: Double?
    ) -> String {

        guard let value else {
            return "--"
        }

        return String(
            format: "%.1f%%",
            value * 100
        )
    }

    private func format(
        _ value: Double?
    ) -> String {

        guard let value else {
            return "--"
        }

        return String(
            format: "%.3f",
            value
        )
    }

    private func milliseconds(
        _ value: Double?
    ) -> String {

        guard let value else {
            return "--"
        }

        return String(
            format: "%.1f ms",
            value
        )
    }

    private func seconds(
        _ milliseconds: Double?
    ) -> String {

        guard let milliseconds else {
            return "--"
        }

        return String(
            format: "%.2f s",
            milliseconds / 1000
        )
    }

    private func memory(
        _ value: Double?
    ) -> String {

        guard let value else {
            return "--"
        }

        return String(
            format: "%.1f MiB",
            value
        )
    }

    private func pageList(
        _ pages: [Int]
    ) -> String {

        pages.isEmpty

            ? "None"

            : pages.map {
                String($0)
            }
            .joined(separator: ", ")
    }

    // MARK: - Run Benchmark

    private func startBenchmark(
        ocr: Bool
    ) {

        guard !busy else {
            return
        }

        exportURL = nil
        exportError = ""

        operation = Task { @MainActor in

            if !Task.isCancelled {

                if ocr {

                    await lab.runOCR()

                } else {

                    await lab.runAI()
                }
            }

            operation = nil
        }
    }
}

#Preview {

    NavigationStack {

        EvaluationLabView()
    }
}

