
import SwiftUI
import UIKit
import AVFoundation

struct CameraPreview: UIViewRepresentable {

    let session: AVCaptureSession
    let onRotation: (CGFloat) -> Void

    func makeUIView(context: Context) -> PreviewView {

        let view = PreviewView()

        view.videoPreviewLayer.videoGravity = .resizeAspectFill

        view.configure(
            session: session,
            onRotation: onRotation
        )

        return view
    }

    func updateUIView(
        _ uiView: PreviewView,
        context: Context
    ) {

        uiView.configure(
            session: session,
            onRotation: onRotation
        )
    }

    final class PreviewView: UIView {

        private var rotationCoordinator:
            AVCaptureDevice.RotationCoordinator?

        private var rotationObservation:
            NSKeyValueObservation?

        private var onRotation: ((CGFloat) -> Void)?

        override class var layerClass: AnyClass {
            AVCaptureVideoPreviewLayer.self
        }

        var videoPreviewLayer: AVCaptureVideoPreviewLayer {
            layer as! AVCaptureVideoPreviewLayer
        }

        func configure(
            session: AVCaptureSession,
            onRotation: @escaping (CGFloat) -> Void
        ) {

            self.onRotation = onRotation

            if videoPreviewLayer.session !== session {

                NotificationCenter.default.removeObserver(self)

                rotationObservation = nil
                rotationCoordinator = nil

                NotificationCenter.default.addObserver(
                    self,
                    selector: #selector(sessionDidStart(_:)),
                    name: AVCaptureSession.didStartRunningNotification,
                    object: session
                )

                videoPreviewLayer.session = session
            }

            configureRotation()
        }

        @objc nonisolated private func sessionDidStart(
            _ notification: Notification
        ) {

            Task { @MainActor [weak self] in
                self?.configureRotation()
            }
        }

        private func configureRotation() {

            guard videoPreviewLayer.connection != nil else {
                return
            }

            if rotationCoordinator == nil {

                guard let device = AVCaptureDevice.default(
                    .builtInWideAngleCamera,
                    for: .video,
                    position: .back
                ) else {
                    return
                }

                let coordinator = AVCaptureDevice.RotationCoordinator(
                    device: device,
                    previewLayer: videoPreviewLayer
                )

                rotationCoordinator = coordinator

                rotationObservation = coordinator.observe(
                    \.videoRotationAngleForHorizonLevelPreview,
                    options: [.new]
                ) { [weak self] _, change in

                    guard let angle = change.newValue else {
                        return
                    }

                    MainActor.assumeIsolated {
                        self?.applyRotation(angle)
                    }
                }
            }

            if let angle = rotationCoordinator?
                .videoRotationAngleForHorizonLevelPreview {

                applyRotation(angle)
            }
        }

        private func applyRotation(_ angle: CGFloat) {

            guard let connection =
                videoPreviewLayer.connection else {
                return
            }

            if connection.isVideoRotationAngleSupported(angle) {

                connection.videoRotationAngle = angle

                onRotation?(angle)
            }

            if connection.isVideoMirroringSupported {

                connection.automaticallyAdjustsVideoMirroring = false
                connection.isVideoMirrored = false
            }
        }
    }
}

