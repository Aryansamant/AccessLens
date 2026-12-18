
import Foundation
import Observation
import AVFoundation
import Speech

@MainActor
@Observable
final class VoiceInputService {

    private(set) var transcript = ""
    private(set) var errorMessage = ""

    private(set) var isPreparing = false
    private(set) var isRecording = false
    private(set) var isTranscribing = false

    var isBusy: Bool {
        isPreparing || isRecording || isTranscribing
    }

    private var recorder: AVAudioRecorder?
    private var recognizer: SFSpeechRecognizer?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var recordingURL: URL?
    private var timer: Task<Void, Never>?

    private var sessionID = UUID()
    private var audioSessionActive = false

    // MARK: - Request Permissions

    private func speechPermission() async -> Bool {

        await withCheckedContinuation {
            (continuation: CheckedContinuation<Bool, Never>) in

            SFSpeechRecognizer.requestAuthorization {
                @Sendable status in

                continuation.resume(
                    returning: status == .authorized
                )
            }
        }
    }

    // MARK: - Start Recording

    func start() async {

        guard !isBusy else { return }

        cancel()

        transcript = ""
        errorMessage = ""
        isPreparing = true

        let id = sessionID

        let microphoneAllowed =
            await AVAudioApplication.requestRecordPermission()

        guard id == sessionID else { return }

        guard microphoneAllowed else {

            fail(
                "Enable microphone access in Settings."
            )

            return
        }

        let speechAllowed = await speechPermission()

        guard id == sessionID else { return }

        guard speechAllowed else {

            fail(
                "Enable speech recognition in Settings."
            )

            return
        }

        guard let localRecognizer =
            SFSpeechRecognizer(
                locale: Locale(identifier: "en-US")
            ),
            localRecognizer.supportsOnDeviceRecognition,
            localRecognizer.isAvailable else {

            fail(
                "On-device English speech recognition is unavailable."
            )

            return
        }

        recognizer = localRecognizer

        do {

            let session = AVAudioSession.sharedInstance()

            try session.setCategory(
                .record,
                mode: .measurement
            )

            try session.setActive(true)

            audioSessionActive = true

            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent(
                    UUID().uuidString
                )
                .appendingPathExtension("m4a")

            recordingURL = url

            let settings: [String: Any] = [
                AVFormatIDKey: kAudioFormatMPEG4AAC,
                AVSampleRateKey: 44100,
                AVNumberOfChannelsKey: 1,
                AVEncoderAudioQualityKey:
                    AVAudioQuality.high.rawValue
            ]

            let audioRecorder = try AVAudioRecorder(
                url: url,
                settings: settings
            )

            recorder = audioRecorder

            guard audioRecorder.record(
                forDuration: 30
            ) else {

                fail("Unable to start recording.")
                return
            }

            isPreparing = false
            isRecording = true

            timer = Task { [weak self] in

                try? await Task.sleep(
                    for: .seconds(30)
                )

                guard !Task.isCancelled,
                      let self,
                      self.sessionID == id else {
                    return
                }

                self.stopAndTranscribe()
            }

        } catch {

            fail(error.localizedDescription)
        }
    }

    // MARK: - Stop and Transcribe

    func stopAndTranscribe() {

        guard isRecording else { return }

        guard let url = recordingURL,
              let recognizer else {

            fail("No recording is available.")
            return
        }

        timer?.cancel()
        timer = nil

        recorder?.stop()
        recorder = nil

        releaseAudioSession()

        isRecording = false
        isTranscribing = true

        let id = sessionID

        let request = SFSpeechURLRecognitionRequest(
            url: url
        )

        // No cloud speech recognition fallback.

        request.requiresOnDeviceRecognition = true
        request.shouldReportPartialResults = false

        recognitionTask = recognizer.recognitionTask(
            with: request
        ) { @Sendable [weak self] result, error in

            let finalText: String?

            if let result, result.isFinal {

                finalText =
                    result.bestTranscription.formattedString

            } else {

                finalText = nil
            }

            let message = error?.localizedDescription

            Task { @MainActor [weak self] in

                guard let self,
                      self.sessionID == id else {
                    return
                }

                if let finalText {

                    self.finish(finalText)

                } else if let message {

                    self.fail(message)
                }
            }
        }

        timer = Task { [weak self] in

            try? await Task.sleep(
                for: .seconds(30)
            )

            guard !Task.isCancelled,
                  let self,
                  self.sessionID == id else {
                return
            }

            self.fail(
                "Speech recognition timed out. Please try again."
            )
        }
    }

    // MARK: - Complete Transcription

    private func finish(_ text: String) {

        let clean = text.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        cancel()

        if clean.isEmpty {

            errorMessage =
                "No speech was recognized. Please try again."

        } else {

            transcript = clean
        }
    }

    private func fail(_ message: String) {

        cancel()
        errorMessage = message
    }

    // MARK: - Audio Session Cleanup

    private func releaseAudioSession() {

        guard audioSessionActive else { return }

        try? AVAudioSession.sharedInstance()
            .setActive(
                false,
                options: .notifyOthersOnDeactivation
            )

        audioSessionActive = false
    }

    // MARK: - Cancel and Delete Temporary Audio

    func cancel() {

        sessionID = UUID()

        timer?.cancel()
        timer = nil

        recognitionTask?.cancel()
        recognitionTask = nil

        recorder?.stop()
        recorder = nil

        recognizer = nil

        releaseAudioSession()

        if let recordingURL {

            try? FileManager.default.removeItem(
                at: recordingURL
            )
        }

        recordingURL = nil

        isPreparing = false
        isRecording = false
        isTranscribing = false
    }
}

