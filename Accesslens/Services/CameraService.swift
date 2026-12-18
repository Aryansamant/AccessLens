
import Foundation
import Observation
import CoreVideo
import CoreGraphics
@preconcurrency import AVFoundation

@MainActor
@Observable
final class CameraService {

    private let worker = CameraSessionWorker()
    private var runID = UUID()

    var isRunning = false
    var statusMessage = "Preparing camera..."
    var frame: DetectionFrame?

    private var rotationAngle: CGFloat = 0

    var session: AVCaptureSession {
        worker.session
    }

    func start() async {

        let currentID = UUID()
        runID = currentID

        guard let description = Bundle.main.object(
            forInfoDictionaryKey: "NSCameraUsageDescription"
        ) as? String, !description.isEmpty else {
            statusMessage = "Camera permission is missing."
            return
        }

        switch AVCaptureDevice.authorizationStatus(for: .video) {

        case .authorized:
            break

        case .notDetermined:

            let granted = await AVCaptureDevice.requestAccess(
                for: .video
            )

            guard !Task.isCancelled,
                  runID == currentID else { return }

            guard granted else {
                statusMessage = "Camera permission denied."
                return
            }

        case .denied, .restricted:

            statusMessage = "Enable camera access in Settings."
            return

        @unknown default:

            statusMessage = "Camera unavailable."
            return
        }

        guard !Task.isCancelled,
              runID == currentID else { return }

        statusMessage = "Loading AI model..."

        let error = await worker.start { [weak self] result in

            Task { @MainActor [weak self] in

                guard let self,
                      self.runID == currentID,
                      result.rotationAngle == self.rotationAngle
                else {
                    return
                }

                self.frame = result
            }
        }

        guard !Task.isCancelled,
              runID == currentID else { return }

        if let error {

            isRunning = false
            statusMessage = error

        } else {

            isRunning = true
            statusMessage = "On-device AI active"
        }
    }

    func updateRotation(_ angle: CGFloat) {

        guard rotationAngle != angle else {
            return
        }

        rotationAngle = angle
        frame = nil

        worker.setRotation(angle)
    }

    func stop() {

        runID = UUID()

        worker.stop()

        isRunning = false
        frame = nil
        statusMessage = "Camera paused."
    }
}

// MARK: - Background Camera Worker

private nonisolated final class CameraSessionWorker:
    NSObject,
    AVCaptureVideoDataOutputSampleBufferDelegate,
    @unchecked Sendable {

    let session = AVCaptureSession()

    private let queue = DispatchQueue(
        label: "com.accesslens.camera",
        qos: .userInitiated
    )

    private let videoOutput = AVCaptureVideoDataOutput()

    private var detector: ObjectDetectionService?

    private var isConfigured = false
    private var rotationAngle: CGFloat = 0

    private var lastAnalysis: TimeInterval = 0

    private var callback:
        (@Sendable (DetectionFrame) -> Void)?

    // MARK: - Start

    func start(
        onResult: @escaping @Sendable (DetectionFrame) -> Void
    ) async -> String? {

        await withCheckedContinuation { continuation in

            queue.async {

                do {

                    if self.detector == nil {
                        self.detector = try ObjectDetectionService()
                    }

                    if !self.isConfigured {

                        try self.configureSession()
                        self.isConfigured = true
                    }

                    self.callback = onResult
                    self.lastAnalysis = 0

                    self.applyRotation()

                    if !self.session.isRunning {
                        self.session.startRunning()
                    }

                    let error: String? = self.session.isRunning
                        ? nil
                        : "Unable to start camera."

                    continuation.resume(returning: error)

                } catch {

                    continuation.resume(
                        returning: error.localizedDescription
                    )
                }
            }
        }
    }

    // MARK: - Configure Camera

    private func configureSession() throws {

        guard let device = AVCaptureDevice.default(
            .builtInWideAngleCamera,
            for: .video,
            position: .back
        ) else {
            throw makeError("Rear camera unavailable.")
        }

        let input = try AVCaptureDeviceInput(device: device)

        session.beginConfiguration()

        defer {
            session.commitConfiguration()
        }

        if session.canSetSessionPreset(.medium) {
            session.sessionPreset = .medium
        }

        guard session.canAddInput(input) else {
            throw makeError("Unable to add camera input.")
        }

        session.addInput(input)

        videoOutput.alwaysDiscardsLateVideoFrames = true

        videoOutput.videoSettings = [
            kCVPixelBufferPixelFormatTypeKey as String:
                kCVPixelFormatType_32BGRA
        ]

        guard session.canAddOutput(videoOutput) else {

            session.removeInput(input)

            throw makeError("Unable to add video output.")
        }

        session.addOutput(videoOutput)

        videoOutput.setSampleBufferDelegate(
            self,
            queue: queue
        )
    }

    // MARK: - Frame Processing

    func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {

        guard let detector,
              let callback,
              let pixelBuffer = CMSampleBufferGetImageBuffer(
                sampleBuffer
              ) else {
            return
        }

        let now = ProcessInfo.processInfo.systemUptime

        // Limit inference to about 4 frames per second.
        guard now - lastAnalysis >= 0.25 else {
            return
        }

        lastAnalysis = now

        let size = CGSize(
            width: CGFloat(CVPixelBufferGetWidth(pixelBuffer)),
            height: CGFloat(CVPixelBufferGetHeight(pixelBuffer))
        )

        let angle = connection.videoRotationAngle

        do {

            let objects = try detector.detect(
                pixelBuffer: pixelBuffer
            )

            let latency = (
                ProcessInfo.processInfo.systemUptime - now
            ) * 1000

            callback(
                DetectionFrame(
                    objects: objects,
                    imageSize: size,
                    latency: latency,
                    rotationAngle: angle,
                    errorMessage: nil
                )
            )

        } catch {

            callback(
                DetectionFrame(
                    objects: [],
                    imageSize: size,
                    latency: 0,
                    rotationAngle: angle,
                    errorMessage: error.localizedDescription
                )
            )
        }
    }

    // MARK: - Rotation

    func setRotation(_ angle: CGFloat) {

        queue.async {

            self.rotationAngle = angle
            self.applyRotation()
        }
    }

    private func applyRotation() {

        guard let connection =
            videoOutput.connection(with: .video) else {
            return
        }

        if connection.isVideoRotationAngleSupported(
            rotationAngle
        ) {
            connection.videoRotationAngle = rotationAngle
        }

        if connection.isVideoMirroringSupported {

            connection.automaticallyAdjustsVideoMirroring = false
            connection.isVideoMirrored = false
        }
    }

    // MARK: - Stop

    func stop() {

        queue.async {

            self.callback = nil

            if self.session.isRunning {
                self.session.stopRunning()
            }
        }
    }

    private func makeError(_ message: String) -> NSError {

        NSError(
            domain: "AccessLens.Camera",
            code: 1,
            userInfo: [
                NSLocalizedDescriptionKey: message
            ]
        )
    }
}

