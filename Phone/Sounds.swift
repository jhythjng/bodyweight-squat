import AVFoundation

/// 한 개마다 나는 띠링 소리와 열 개마다 나는 또로로롱 소리, 우리말 안내.
/// 소리는 모두 여기서 만든다. 듣던 음악은 끄지 않는다.
final class Sounds {
    private let volumes: Volumes
    private let engine = AVAudioEngine()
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
    /// 웹 게임이 만들어 건네준 소리.
    private var learned: [String: AVAudioPCMBuffer] = [:]
    /// 겹쳐 나도록 돌아가며 쓴다. 재생기의 크기는 조금씩 바뀌므로, 크기가 다른 두 종류가 한 재생기를 나눠 쓰면 첫머리가 샌다.
    private let melodies = (0..<2).map { _ in AVAudioPlayerNode() }
    private let effects = (0..<5).map { _ in AVAudioPlayerNode() }
    private let wind = AVAudioPlayerNode()
    private var turn = 0
    /// 재생기마다 지금 내는 소리의 원래 크기. 막대를 움직이면 나고 있는 소리도 바로 바뀐다.
    private var playing: [ObjectIdentifier: Float] = [:]
    /// 게임이 바라는 둘레 소리의 크기와, 크기를 고르는 동안 들려줄 크기.
    private var breeze = 0.0, sample = 0.0
    private var tune: String?
    private var sampleEnd: DispatchWorkItem?

    init(_ volumes: Volumes) {
        self.volumes = volumes
        coin = makeCoin()
        power = makePower()
        win = makeWin()
        for node in [wind] + melodies + effects {
            engine.attach(node)
            engine.connect(node, to: engine.mainMixerNode, format: format)
        }
        wind.volume = 0
        volumes.onChange = { [weak self] in self?.mix() }
        mix()
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let voice = AVSpeechSynthesisVoice(language: "ko-KR")
            DispatchQueue.main.async { self?.voice = voice }
        }
        for name in [Notification.Name.AVAudioEngineConfigurationChange, AVAudioSession.interruptionNotification] {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                guard let self, self.isOn else { return }
                // 티비나 이어폰으로 소리 나는 곳이 바뀌면 엔진이 멈추고 이어지던 소리도 사라진다.
                if !self.engine.isRunning { self.engine.connect(self.engine.mainMixerNode, to: self.engine.outputNode, format: nil) }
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
        guard engine.isRunning else { return }
        wind.stop()
        mix()
    }

    /// 고른 크기를 지금 나는 소리에 맞춘다.
    private func mix() {
        engine.mainMixerNode.outputVolume = volumes.gain(.master)
        for (kind, nodes) in [(Volumes.Kind.melody, melodies), (.effect, effects)] {
            for node in nodes { node.volume = (playing[ObjectIdentifier(node)] ?? 1) * volumes.gain(kind) }
        }
        let level = max(breeze, sample)
        wind.volume = Float(min(1, level)) * min(3, volumes.gain(.wind))
        guard level > 0, isOn, engine.isRunning, !wind.isPlaying, let sound = learned["wind"] ?? hush else { return }
        wind.scheduleBuffer(sound, at: nil, options: [.loops, .interrupts])
        wind.play()
    }

    /// 크기를 고를 때 들려준다. 운동 전에도 들린다.
    func preview(_ kind: Volumes.Kind) {
        if !isOn || !engine.isRunning { start() }
        switch kind {
        case .master, .melody: if let tune { play(tune, volume: 1) } else { play(coin, .melody) }
        case .effect: play(win, .effect)
        case .voice: say("하나")
        case .wind:
            sample = 0.18
            mix()
            sampleEnd?.cancel()
            let end = DispatchWorkItem { [weak self] in
                self?.sample = 0
                self?.mix()
            }
            sampleEnd = end
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.4, execute: end)
        }
    }

    /// 게임을 열기 전에 바람 크기를 고를 때 들려줄 소리.
    private lazy var hush: AVAudioPCMBuffer? = {
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 132_300), let out = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = 132_300
        var slow: Float = 0
        for i in 0..<132_300 {
            slow = slow * 0.94 + Float.random(in: -1...1) * 0.06
            out[i] = slow * 0.6
        }
        return looped(buffer)
    }()

    func stop() {
        guard isOn else { return }
        isOn = false
        breeze = 0
        sample = 0
        mix()
        // 마지막 소리가 끝난 뒤에 끈다.
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            guard let self, !self.isOn else { return }
            for node in [self.wind] + self.melodies + self.effects { node.stop() }
            self.engine.stop()
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }

    func rep(_ number: Int) { play(number % 10 == 0 ? power : coin, .melody) }

    // MARK: 웹 게임

    /// - Parameter data: 44.1kHz 한 채널, 16비트 소리.
    func learn(_ key: String, _ data: Data) {
        let count = data.count / 2
        guard count > 0, let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(count)),
              let out = buffer.floatChannelData?[0] else { return }
        buffer.frameLength = AVAudioFrameCount(count)
        data.withUnsafeBytes { bytes in
            for i in 0..<count { out[i] = Float(Int16(littleEndian: bytes.loadUnaligned(fromByteOffset: i * 2, as: Int16.self))) / 32_767 }
        }
        // 앞 게임이나 앞 코스의 둘레 소리가 이어지지 않게 한다.
        if key == "wind" { wind.stop() }
        learned[key] = key == "wind" ? looped(buffer) : buffer
        if key == "wind" { mix() } else if Self.kind(key) == .melody { tune = key }
    }

    /// 끝과 처음을 겹쳐 이어지는 자리에서 튀지 않게 한다.
    private func looped(_ buffer: AVAudioPCMBuffer) -> AVAudioPCMBuffer {
        let fade = 13_230, count = Int(buffer.frameLength) - fade
        guard count > fade, let wave = buffer.floatChannelData?[0] else { return buffer }
        for i in 0..<fade {
            let part = Float(i) / Float(fade)
            wave[i] = wave[i] * part.squareRoot() + wave[count + i] * (1 - part).squareRoot()
        }
        buffer.frameLength = AVAudioFrameCount(count)
        return buffer
    }

    func play(_ key: String, volume: Double) { play(learned[key], Self.kind(key), volume) }

    /// 바람이나 물결 같은 둘레 소리의 크기. 0부터 1까지.
    func blow(_ level: Double) {
        breeze = max(0, min(1, level))
        mix()
    }

    /// 한 개마다 나는 소리의 이름에는 rep과 번호가 붙어 있다.
    private static func kind(_ key: String) -> Volumes.Kind { key.contains("rep") ? .melody : .effect }

    /// 게임에서 상대를 쓰러뜨렸을 때.
    func victory() { play(win, .effect) }

    private func play(_ sound: AVAudioPCMBuffer?, _ kind: Volumes.Kind, _ volume: Double = 1) {
        if !engine.isRunning { start() }
        let gain = volumes.gain(kind), nodes = kind == .melody ? melodies : effects
        guard engine.isRunning, let sound, gain > 0 else { return }
        turn += 1
        let node = nodes[turn % nodes.count]
        playing[ObjectIdentifier(node)] = Float(volume)
        node.volume = Float(volume) * gain
        node.scheduleBuffer(sound, at: nil, options: .interrupts)
        node.play()
    }

    func say(_ text: String, rate: Float = 1) {
        // 말소리는 시스템이 따로 내므로 전체 소리까지 곱한다. 끄면 듣던 음악도 줄이지 않는다.
        let volume = volumes.gain(.voice) * volumes.gain(.master)
        guard let voice, volume > 0 else { return }
        if synthesizer.isSpeaking { synthesizer.stopSpeaking(at: .immediate) }
        let words = AVSpeechUtterance(string: text)
        words.voice = voice
        words.volume = min(1, volume)
        words.rate = min(AVSpeechUtteranceMaximumSpeechRate, AVSpeechUtteranceDefaultSpeechRate * rate)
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
