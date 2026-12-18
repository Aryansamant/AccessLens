import Foundation
import AVFoundation

@MainActor
final class SpeechService {

    private let synthesizer = AVSpeechSynthesizer()

    // MARK: - Speak Text

    func speak(
        text: String,
        speed: Float = 0.5
    ) {

        let cleanText = text.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        guard !cleanText.isEmpty else {
            print("Speech Error: No text available.")
            return
        }

        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }

        // MARK: - Configure Audio Session

        do {
            let audioSession = AVAudioSession.sharedInstance()

            try audioSession.setCategory(
                .playback,
                mode: .default,
                options: [.mixWithOthers]
            )

            try audioSession.setActive(true)

            synthesizer.usesApplicationAudioSession = true

            print("Audio session activated successfully.")

        } catch {
            print("Audio Session Error: \(error.localizedDescription)")
            return
        }

        // MARK: - Speech Configuration

        let utterance = AVSpeechUtterance(
            string: cleanText
        )

        utterance.voice = AVSpeechSynthesisVoice(
            language: "en-US"
        )

        utterance.rate = min(
            max(speed, AVSpeechUtteranceMinimumSpeechRate),
            AVSpeechUtteranceMaximumSpeechRate
        )

        utterance.pitchMultiplier = 1.0
        utterance.volume = 1.0
        utterance.preUtteranceDelay = 0.1

        synthesizer.speak(utterance)

        print("Speaking: \(cleanText)")
    }

    // MARK: - Stop Reading

    func stop() {
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
    }
}
