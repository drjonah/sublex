import AVFoundation
import Foundation

struct PronunciationRequest: Equatable {
    var text: String
    var language: String
    var voiceIdentifier: String?
    var rate: Float
}

protocol SpeechSynthesizing: AnyObject {
    var isSpeaking: Bool { get }
    @discardableResult
    func stopSpeaking(at boundary: AVSpeechBoundary) -> Bool
    func speak(_ utterance: AVSpeechUtterance)
}

extension AVSpeechSynthesizer: SpeechSynthesizing {}

protocol PronunciationSpeaking: AnyObject {
    func speak(word: String)
    func stop()
}

enum PronunciationVoicePicker {
    static func bestUSEnglish(from voices: [AVSpeechSynthesisVoice]) -> AVSpeechSynthesisVoice? {
        let us = voices.filter { voice in
            let language = voice.language.replacingOccurrences(of: "_", with: "-")
            return language == "en-US" || language.hasPrefix("en-US")
        }
        let ranked = us.sorted { qualityRank($0) > qualityRank($1) }
        if let best = ranked.first { return best }
        if let english = voices.first(where: { $0.language.hasPrefix("en") }) { return english }
        return AVSpeechSynthesisVoice(language: "en-US")
    }

    static func qualityRank(_ voice: AVSpeechSynthesisVoice) -> Int {
        switch voice.quality {
        case .premium: return 3
        case .enhanced: return 2
        default: return 1
        }
    }
}

/// Offline pronunciation. Stops any in-flight utterance before speaking the next word.
final class PronunciationService: ObservableObject, PronunciationSpeaking {
    private let synthesizer: SpeechSynthesizing
    private let voices: () -> [AVSpeechSynthesisVoice]
    private(set) var lastRequest: PronunciationRequest?

    init(
        synthesizer: SpeechSynthesizing = AVSpeechSynthesizer(),
        voices: @escaping () -> [AVSpeechSynthesisVoice] = { AVSpeechSynthesisVoice.speechVoices() }
    ) {
        self.synthesizer = synthesizer
        self.voices = voices
    }

    static func request(
        for text: String,
        voices: [AVSpeechSynthesisVoice] = AVSpeechSynthesisVoice.speechVoices()
    ) -> PronunciationRequest {
        let voice = PronunciationVoicePicker.bestUSEnglish(from: voices)
        return PronunciationRequest(
            text: text,
            language: voice?.language ?? "en-US",
            voiceIdentifier: voice?.identifier,
            rate: AVSpeechUtteranceDefaultSpeechRate
        )
    }

    func speak(word: String) {
        speak(Self.request(for: word, voices: voices()))
    }

    func speak(_ request: PronunciationRequest) {
        stop()
        lastRequest = request
        let utterance = AVSpeechUtterance(string: request.text)
        utterance.rate = request.rate
        if let identifier = request.voiceIdentifier, let voice = AVSpeechSynthesisVoice(identifier: identifier) {
            utterance.voice = voice
        } else {
            utterance.voice = AVSpeechSynthesisVoice(language: request.language)
        }
        synthesizer.speak(utterance)
    }

    func stop() {
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
    }
}
