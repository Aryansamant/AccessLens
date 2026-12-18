
import SwiftUI
import Foundation
import AVFoundation

struct CameraBenchmarkView: View {

    @State private var camera = CameraService()

    @State private var samples:
        [CameraEvaluationSample] = []

    @State private var collecting = false

    @State private var warmupRemaining = 5
    @State private var errorFrames = 0

    @State private var firstSampleTime:
        TimeInterval?

    @State private var memoryBefore:
        Double?

    @State private var memoryAfter:
        Double?

    @State private var thermalBefore = ""
    @State private var thermalAfter = ""

    @State private var status = "Ready"

    @State private var startedAt = Date()

    @State private var timeout:
        Task<Void, Never>?

    @State private var exportURL: URL?

    @Environment(\.scenePhase)
    private var scenePhase

    private let targetSamples = 30

    private var latencies: [Double] {

        samples.map(\.latencyMS)
    }

    private var updateRate: Double? {

        guard samples.count > 1,
              let last = samples.last,
              last.elapsedSeconds > 0 else {
            return nil
        }

        return Double(samples.count - 1) /
            last.elapsedSeconds
    }

    var body: some View {

        ScrollView {

            VStack(alignment: .leading, spacing: 22) {

                Text("Camera Benchmark")
                    .font(.largeTitle.bold())
                    .accessibilityAddTraits(.isHeader)

                Text(
                    "Measure live object detection on your device using the existing Core ML pipeline."
                )
                .font(.subheadline)
                .foregroundStyle(.secondary)

                CameraPreview(
                    session: camera.session
                ) { angle in

                    Task { @MainActor in

                        camera.updateRotation(angle)
                    }
                }
                .frame(height: 300)
                .clipShape(
                    RoundedRectangle(
                        cornerRadius: 22
                    )
                )
                .accessibilityLabel(
                    "Camera benchmark preview"
                )

                Text(camera.statusMessage)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Button {

                    startBenchmark()

                } label: {

                    Label(
                        "Collect 30 Detection Samples",
                        systemImage: "play.circle.fill"
                    )
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(12)
                }
                .buttonStyle(.borderedProminent)
                .disabled(
                    collecting ||
                    !camera.isRunning
                )

                if collecting {

                    ProgressView(
                        value: Double(samples.count),
                        total: Double(targetSamples)
                    )
                    .tint(.teal)

                    Text(
                        "\(samples.count)/\(targetSamples) samples collected"
                    )
                    .font(.subheadline)

                    if warmupRemaining > 0 {

                        Text(
                            "Warming up: \(warmupRemaining) frames remaining"
                        )
                        .font(.caption)
                    }

                    Button("Stop Benchmark") {

                        finish(
                            message:
                                "Stopped. Partial results."
                        )
                    }
                    .buttonStyle(.bordered)
                }

                Text(status)
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                if !samples.isEmpty {

                    resultsSection
                }

                if !samples.isEmpty && !collecting {

                    exportSection
                }

                Text(
                    "Detection update rate measures analyzed frames delivered to this view. It is not the raw camera FPS. Latency measures the existing detection pipeline, not complete end-to-end display latency."
                )
                .font(.caption)
                .foregroundStyle(.secondary)

                Text(
                    "Keep the phone orientation, lighting and camera subject consistent during a run."
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            .padding(20)
        }
        .navigationTitle("Vision Benchmark")
        .navigationBarTitleDisplayMode(.inline)

        .task(id: scenePhase) {

            if scenePhase == .active {

                await camera.start()

            } else {

                finish(
                    message:
                        "Interrupted. Partial results."
                )

                camera.stop()
            }
        }

        .onChange(
            of: camera.frame?.id
        ) { _, _ in

            collectFrame()
        }

        .onDisappear {

            finish(
                message:
                    "Stopped. Partial results."
            )

            camera.stop()
        }
    }

    // MARK: - Start Experiment

    private func startBenchmark() {

        guard !collecting,
              camera.isRunning else {
            return
        }

        timeout?.cancel()

        samples.removeAll()

        warmupRemaining = 5
        errorFrames = 0

        firstSampleTime = nil

        memoryBefore =
            BenchmarkResources.memoryMiB()

        memoryAfter = nil

        thermalBefore =
            BenchmarkResources.thermalState()

        thermalAfter = ""

        startedAt = Date()

        exportURL = nil

        status = "Collecting detection measurements..."

        collecting = true

        timeout = Task { @MainActor in

            try? await Task.sleep(
                for: .seconds(30)
            )

            guard !Task.isCancelled,
                  collecting else {
                return
            }

            finish(
                message:
                    "Timed out. Partial results."
            )
        }
    }

    // MARK: - Process Measured Frame

    private func collectFrame() {

        guard collecting,
              let frame = camera.frame else {
            return
        }

        guard frame.errorMessage == nil else {

            errorFrames += 1
            return
        }

        guard frame.latency.isFinite,
              frame.latency > 0 else {
            return
        }

        if warmupRemaining > 0 {

            warmupRemaining -= 1
            return
        }

        let now =
            ProcessInfo.processInfo.systemUptime

        if firstSampleTime == nil {

            firstSampleTime = now
        }

        let elapsed =
            now - (firstSampleTime ?? now)

        let sample = CameraEvaluationSample(
            id: samples.count + 1,
            latencyMS: frame.latency,
            elapsedSeconds: elapsed,
            detectionCount: frame.objects.count
        )

        samples.append(sample)

        if samples.count >= targetSamples {

            finish(
                message:
                    "Benchmark complete"
            )
        }
    }

    // MARK: - Complete Experiment

    private func finish(
        message: String
    ) {

        guard collecting else {
            return
        }

        collecting = false

        timeout?.cancel()
        timeout = nil

        memoryAfter =
            BenchmarkResources.memoryMiB()

        thermalAfter =
            BenchmarkResources.thermalState()

        status = message
    }

    // MARK: - Results Dashboard

    private var resultsSection: some View {

        VStack(alignment: .leading, spacing: 14) {

            Text("Measured Results")
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)

            resultRow(
                "Samples",
                value: "\(samples.count)"
            )

            resultRow(
                "Mean Detection Latency",
                value: format(
                    EvaluationMetrics.mean(latencies),
                    suffix: "ms"
                )
            )

            resultRow(
                "Median Latency",
                value: format(
                    EvaluationMetrics.percentile(
                        latencies,
                        0.50
                    ),
                    suffix: "ms"
                )
            )

            resultRow(
                "P95 Detection Latency",
                value: format(
                    EvaluationMetrics.percentile(
                        latencies,
                        0.95
                    ),
                    suffix: "ms"
                )
            )

            resultRow(
                "Minimum Latency",
                value: format(
                    latencies.min(),
                    suffix: "ms"
                )
            )

            resultRow(
                "Maximum Latency",
                value: format(
                    latencies.max(),
                    suffix: "ms"
                )
            )

            resultRow(
                "Detection Update Rate",
                value: format(
                    updateRate,
                    suffix: "Hz"
                )
            )

            resultRow(
                "Memory Before",
                value: format(
                    memoryBefore,
                    suffix: "MiB"
                )
            )

            resultRow(
                "Memory After",
                value: format(
                    memoryAfter,
                    suffix: "MiB"
                )
            )

            resultRow(
                "Thermal State Before",
                value: thermalBefore
            )

            resultRow(
                "Thermal State After",
                value: thermalAfter.isEmpty
                    ? "--"
                    : thermalAfter
            )

            resultRow(
                "Error Frames",
                value: "\(errorFrames)"
            )
        }
        .padding(18)
        .background(
            .regularMaterial,
            in: RoundedRectangle(
                cornerRadius: 22
            )
        )
    }

    private func resultRow(
        _ title: String,
        value: String
    ) -> some View {

        HStack {

            Text(title)
                .foregroundStyle(.secondary)

            Spacer()

            Text(value)
                .fontWeight(.semibold)
                .monospacedDigit()
        }
        .font(.subheadline)
        .accessibilityElement(children: .combine)
    }

    // MARK: - CSV Export

    private var exportSection: some View {

        VStack(spacing: 12) {

            Button {

                do {

                    exportURL =
                        try exportResults()

                } catch {

                    status =
                        error.localizedDescription
                }

            } label: {

                Label(
                    "Prepare Camera CSV",
                    systemImage: "tablecells"
                )
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)

            if let exportURL {

                ShareLink(item: exportURL) {

                    Label(
                        "Share Camera CSV",
                        systemImage:
                            "square.and.arrow.up"
                    )
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
        }
    }

    private func exportResults() throws -> URL {

        var rows: [[String]] = [[

            "device",
            "timestamp",
            "sample",
            "detection_latency_ms",
            "elapsed_seconds",
            "detection_count",
            "memory_before_mib",
            "memory_after_mib",
            "thermal_before",
            "thermal_after",
            "error_frames",
            "run_status"
        ]]

        for sample in samples {

            rows.append([

                BenchmarkResources.deviceDescription,
                startedAt.ISO8601Format(),

                String(sample.id),

                BenchmarkCSV.number(
                    sample.latencyMS
                ),

                BenchmarkCSV.number(
                    sample.elapsedSeconds
                ),

                String(sample.detectionCount),

                BenchmarkCSV.number(memoryBefore),
                BenchmarkCSV.number(memoryAfter),

                thermalBefore,
                thermalAfter,

                String(errorFrames),

                status
            ])
        }

        return try BenchmarkCSV.write(
            rows: rows,
            name: "AccessLens-Camera"
        )
    }

    private func format(
        _ value: Double?,
        suffix: String
    ) -> String {

        guard let value else {
            return "--"
        }

        return String(
            format: "%.2f",
            value
        ) + " " + suffix
    }
}

#Preview {

    NavigationStack {

        CameraBenchmarkView()
    }
}

