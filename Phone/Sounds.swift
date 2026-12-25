import AVFoundation

/// 한 개마다 나는 띠링 소리와 열 개마다 나는 또로로롱 소리, 우리말 안내.
/// 소리는 모두 여기서 만든다. 듣던 음악은 끄지 않는다.
final class Sounds {
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
    private lazy var synthesizer = {
        let result = AVSpeechSynthesizer()
        // 안내 말은 시스템 소리로 내보내 음악을 잠깐 줄이고, 효과음과 섞이게 한다.
        result.usesApplicationAudioSession = false
        return result
    }()
    /// 처음 불러올 때 오래 걸릴 수 있어 뒤에서 불러온다. 그동안은 말하지 않는다.
    private var voice: AVSpeechSynthesisVoice?
    // 첫 소리가 늦지 않게 미리 만들어 둔다.
    private var coin, power, win: AVAudioPCMBuffer?
    private func makeCoin() -> AVAudioPCMBuffer? { make([(784, 0, 0.13, 0.26), (1174.7, 0.08, 0.6, 0.26)]) }
    private func makePower() -> AVAudioPCMBuffer? { make([60, 64, 67, 69, 72, 62, 66, 69, 71, 74, 64, 68, 71, 73, 76, 80, 83, 88].enumerated().map {
        (440 * pow(2, (Double($1) - 62) / 12), Double($0) * 0.043, $0 == 17 ? 0.42 : 0.11, 0.2)
    }) }
    private func makeWin() -> AVAudioPCMBuffer? { make([(523.3, 0, 0.16, 0.2), (659.3, 0.12, 0.16, 0.2), (784, 0.24, 0.16, 0.2), (1046.5, 0.36, 0.7, 0.24), (784, 0.36, 0.7, 0.12)]) }
    private var isOn = false

    init() {
        coin = makeCoin()
        power = makePower()
        win = makeWin()
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let voice = AVSpeechSynthesisVoice(language: "ko-KR")
            DispatchQueue.main.async { self?.voice = voice }
        }
        for name in [Notification.Name.AVAudioEngineConfigurationChange, AVAudioSession.interruptionNotification] {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                guard let self, self.isOn else { return }
                self.start()
            }
        }
    }

    /// 운동하는 동안 켜 둔다. 화면이 꺼져도 소리가 난다.
    func start() {
        isOn = true
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, options: .mixWithOthers)
        // 소리 내기를 부른 뒤 스피커까지 가는 시간을 줄인다.
        try? session.setPreferredIOBufferDuration(0.005)
        try? session.setActive(true)
        guard !engine.isRunning else { return }
        try? engine.start()
        if engine.isRunning { player.play() }
    }

    func stop() {
        guard isOn else { return }
        isOn = false
        // 마지막 소리가 끝난 뒤에 끈다.
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            guard let self, !self.isOn else { return }
            self.player.stop()
            self.engine.stop()
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }

    func rep(_ number: Int) { play(number % 10 == 0 ? power : coin) }

    /// 게임에서 상대를 쓰러뜨렸을 때.
    func victory() { play(win) }

    private func play(_ sound: AVAudioPCMBuffer?) {
        if !engine.isRunning { start() }
        guard engine.isRunning, let sound else { return }
        player.scheduleBuffer(sound, at: nil, options: .interrupts)
        if !player.isPlaying { player.play() }
    }

    func say(_ text: String) {
        guard let voice else { return }
        if synthesizer.isSpeaking { synthesizer.stopSpeaking(at: .immediate) }
        let words = AVSpeechUtterance(string: text)
        words.voice = voice
        synthesizer.speak(words)
    }

    /// 둥근 세모파에 네모파를 조금 섞고 높은 소리를 깎아 부드럽게 한다.
    private func make(_ notes: [(pitch: Double, start: Double, length: Double, volume: Double)]) -> AVAudioPCMBuffer? {
        let rate = format.sampleRate
        let count = Int(((notes.map { $0.start + $0.length }.max() ?? 0) + 0.05) * rate)
        var wave = [Double](repeating: 0, count: count)
        for note in notes {
            for i in 0..<Int(note.length * rate) {
                let t = Double(i) / rate, phase = (t * note.pitch).truncatingRemainder(dividingBy: 1)
                let round = 1 - 4 * abs((phase + 0.25).truncatingRemainder(dividingBy: 1) - 0.5)
                let square = phase < 0.5 ? 0.1 : -0.1
                let loud = t < 0.009 ? t / 0.009 : pow(0.0006 / note.volume, (t - 0.009) / (note.length - 0.009))
                let at = Int(note.start * rate) + i
                if at < count { wave[at] += (round + square) * loud * note.volume }
            }
        }
        // 2.6kHz 위를 깎는 필터
        let w = 2 * Double.pi * 2_600 / rate, alpha = sin(w) / (2 * 0.8), a0 = 1 + alpha
        let b = (1 - cos(w)) / 2 / a0, a1 = -2 * cos(w) / a0, a2 = (1 - alpha) / a0
        var z1 = 0.0, z2 = 0.0
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(count)),
              let out = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = AVAudioFrameCount(count)
        for (i, x) in wave.enumerated() {
            let y = b * x + z1
            z1 = 2 * b * x - a1 * y + z2
            z2 = b * x - a2 * y
            out[i] = Float(max(-1, min(1, y * 1.6)))
        }
        return buffer
    }
}
