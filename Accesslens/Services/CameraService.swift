
import Foundation
import Observation
@preconcurrency import AVFoundation

@MainActor
@Observable
final class CameraService {

    private let worker = CameraSessionWorker()

    var isRunning = false
    var statusMessage = "Preparing camera..."

    var session: AVCaptureSession {
        worker.session
    }

    // MARK: - Camera Permission

    func start() async {

        guard let description = Bundle.main.object(
            forInfoDictionaryKey: "NSCameraUsageDescription"
        ) as? String, !description.isEmpty else {
            statusMessage = "Camera permission is missing in Xcode."
            return
        }

        switch AVCaptureDevice.authorizationStatus(for: .video) {

        case .authorized:
            break

        case .notDetermined:

            let granted = await AVCaptureDevice.requestAccess(
                for: .video
            )

            guard !Task.isCancelled else { return }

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

        guard !Task.isCancelled else { return }

        // MARK: - Start Camera

        statusMessage = "Starting camera..."

        let error = await worker.start()

        guard !Task.isCancelled else { return }

        if let error {
            isRunning = false
            statusMessage = error
        } else {
            isRunning = true
            statusMessage = "Camera active"
        }
    }

    // MARK: - Stop Camera

    func stop() {
        worker.stop()
        isRunning = false
        statusMessage = "Camera paused."
    }
}

// MARK: - Background Camera Worker

private nonisolated final class CameraSessionWorker:
    @unchecked Sendable {

    let session = AVCaptureSession()

    private let queue = DispatchQueue(
        label: "com.accesslens.camera",
        qos: .userInitiated
    )

    private var isConfigured = false

    func start() async -> String? {

        await withCheckedContinuation { continuation in

            queue.async {

                if !self.isConfigured {

                    if let error = self.configureSession() {
                        continuation.resume(returning: error)
                        return
                    }

                    self.isConfigured = true
                }

                if !self.session.isRunning {
                    self.session.startRunning()
                }

                let error: String? = self.session.isRunning
                    ? nil
                    : "Unable to start camera."

                continuation.resume(returning: error)
            }
        }
    }

    private func configureSession() -> String? {

        guard let device = AVCaptureDevice.default(
            .builtInWideAngleCamera,
            for: .video,
            position: .back
        ) else {
            return "Rear camera not available."
        }

        do {

            let input = try AVCaptureDeviceInput(
                device: device
            )

            session.beginConfiguration()

            defer {
                session.commitConfiguration()
            }

            if session.canSetSessionPreset(.medium) {
                session.sessionPreset = .medium
            }

            guard session.canAddInput(input) else {
                return "Unable to configure camera input."
            }

            session.addInput(input)

            return nil

        } catch {
            return error.localizedDescription
        }
    }

    func stop() {

        queue.async {

            if self.session.isRunning {
                self.session.stopRunning()
            }
        }
    }
}
