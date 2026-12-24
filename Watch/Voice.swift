import AVFoundation

/// 개수를 소리 내어 읽는다. 듣던 음악은 읽는 동안만 작아진다.
final class Voice: NSObject, AVSpeechSynthesizerDelegate {
    private let synthesizer = AVSpeechSynthesizer()
    private let voice = AVSpeechSynthesisVoice(language: "ko-KR")

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    func say(_ text: String) {
        // 빠르게 할 때 말이 밀리지 않도록 앞말을 끊는다.
        if synthesizer.isSpeaking { synthesizer.stopSpeaking(at: .immediate) }
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .voicePrompt, options: .duckOthers)
        try? session.setActive(true)
        let words = AVSpeechUtterance(string: text)
        words.voice = voice
        synthesizer.speak(words)
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}
