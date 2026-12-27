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
    private var coin, power, win, beep, horn: AVAudioPCMBuffer?
    private func makeCoin() -> AVAudioPCMBuffer? { make([(784, 0, 0.13, 0.26), (1174.7, 0.08, 0.6, 0.26)]) }
    private func makePower() -> AVAudioPCMBuffer? { make([60, 64, 67, 69, 72, 62, 66, 69, 71, 74, 64, 68, 71, 73, 76, 80, 83, 88].enumerated().map {
        (440 * pow(2, (Double($1) - 62) / 12), Double($0) * 0.043, $0 == 17 ? 0.42 : 0.11, 0.2)
    }) }
    private func makeWin() -> AVAudioPCMBuffer? { make([(523.3, 0, 0.16, 0.2), (659.3, 0.12, 0.16, 0.2), (784, 0.24, 0.16, 0.2), (1046.5, 0.36, 0.7, 0.24), (784, 0.36, 0.7, 0.12)]) }
    private var isOn = false
    /// 티비에 이어져 있는 동안. 소리 길이 아이폰으로 돌아가지 않게 붙잡아 둔다.
    private var isOnTV = false
    /// 티비로 가지 않아 다른 앱과 섞지 않고 내 보는 중.
    private var isAlone = false
    /// 들리지 않을 만큼 작은 소리. 짧은 소리만 띄엄띄엄 내면 티비로 옮겨 가지 못하고 아이폰에서 나므로 쉬지 않고 낸다.
    private let thread = AVAudioPlayerNode()
    /// 웹 게임이 만들어 건네준 소리.
    private var learned: [String: AVAudioPCMBuffer] = [:]
    /// 겹쳐 나도록 돌아가며 쓴다. 재생기의 크기는 조금씩 바뀌므로, 크기가 다른 두 종류가 한 재생기를 나눠 쓰면 첫머리가 샌다.
    private let melodies = (0..<2).map { _ in AVAudioPlayerNode() }
    private let effects = (0..<5).map { _ in AVAudioPlayerNode() }
    private let wind = AVAudioPlayerNode()
    /// 웹 게임이 깔아 두는 가락. 끝과 처음이 이어지게 만들어 온다.
    private let band = AVAudioPlayerNode()
    private var song: String?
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
        beep = make([(880, 0, 0.18, 0.24)])
        horn = make([(1318.5, 0, 0.55, 0.28), (1760, 0, 0.55, 0.12)])
        for node in [wind, band, thread] + melodies + effects {
            engine.attach(node)
            engine.connect(node, to: engine.mainMixerNode, format: format)
        }
        wind.volume = 0
        band.volume = 0
        volumes.onChange = { [weak self] in self?.mix() }
        mix()
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let voice = AVSpeechSynthesisVoice(language: "ko-KR")
            DispatchQueue.main.async { self?.voice = voice }
        }
        NotificationCenter.default.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { [weak self] _ in self?.checkRoute() }
        for name in [Notification.Name.AVAudioEngineConfigurationChange, AVAudioSession.interruptionNotification] {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                guard let self, self.isOn else { return }
                // 티비나 이어폰으로 소리 나는 곳이 바뀌면 엔진이 멈추고 이어지던 소리도 사라진다.
                if !self.engine.isRunning { self.engine.connect(self.engine.mainMixerNode, to: self.engine.outputNode, format: nil) }
                self.start(isBusy: self.isBusy)
            }
        }
    }

    /// 운동하는 동안 켜 둔다. 화면이 꺼져도 소리가 난다.
    func start() {
        if !isBusy { tries = 0 }
        start(isBusy: true)
    }

    /// 운동이나 게임이 소리를 쓰는 중.
    private var isBusy = false

    private func start(isBusy: Bool) {
        self.isBusy = isBusy
        isOn = true
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, options: isOnTV && isAlone ? [] : .mixWithOthers)
        // 소리 내기를 부른 뒤 스피커까지 가는 시간을 줄인다.
        try? session.setPreferredIOBufferDuration(isOnTV ? 0.02 : 0.005)
        try? session.setActive(true)
        guard !engine.isRunning else { return }
        try? engine.start()
        guard engine.isRunning else { return }
        wind.stop()
        band.stop()
        thread.stop()
        if let murmur {
            thread.scheduleBuffer(murmur, at: nil, options: .loops)
            thread.play()
        }
        mix()
    }

    private lazy var murmur: AVAudioPCMBuffer? = {
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 44_100), let out = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = 44_100
        for i in 0..<44_100 { out[i] = Float.random(in: -1...1) * 0.00012 }
        return buffer
    }()

    // MARK: 티비

    /// 티비를 이으면 운동을 시작하기 전부터 소리 길을 열어 두고, 끊을 때까지 닫지 않는다.
    func follow(tv isOnTV: Bool) {
        guard self.isOnTV != isOnTV else { return }
        self.isOnTV = isOnTV
        isAlone = false
        tries = 0
        // 말소리도 효과음과 같은 길로 낸다.
        synthesizer.usesApplicationAudioSession = isOnTV
        if isOnTV {
            reopen()
            for wait in [1.5, 4, 8] { DispatchQueue.main.asyncAfter(deadline: .now() + wait) { [weak self] in self?.checkRoute() } }
        } else if isBusy {
            reopen()
        } else {
            close()
        }
    }

    /// 지금 소리가 나는 곳. 티비에 이었는데도 아이폰 스피커면 길을 새로 연다.
    private func checkRoute() {
        guard isOnTV else { return }
        let ports = AVAudioSession.sharedInstance().currentRoute.outputs.map(\.portType)
        let line = "sound \(ports.map(\.rawValue).joined(separator: "+"))\(isAlone ? " alone" : "")"
        if line != noted { noted = line; TV.note(line) }
        guard ports.isEmpty || ports.contains(.builtInSpeaker) || ports.contains(.builtInReceiver), Date().timeIntervalSince(retried) > 3, tries < 4 else { return }
        retried = Date()
        tries += 1
        // 다른 앱과 섞이는 소리는 아이폰에 남기도 한다. 두 번째부터는 혼자 내겠다고 한다.
        isAlone = tries > 1
        reopen()
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.5) { [weak self] in self?.checkRoute() }
    }

    private var noted = "", retried = Date.distantPast, tries = 0

    private func reopen() {
        engine.stop()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        engine.connect(engine.mainMixerNode, to: engine.outputNode, format: nil)
        start(isBusy: isBusy)
    }

    /// 고른 크기를 지금 나는 소리에 맞춘다.
    private func mix() {
        engine.mainMixerNode.outputVolume = volumes.gain(.master)
        for (kind, nodes) in [(Volumes.Kind.melody, melodies), (.effect, effects)] {
            for node in nodes { node.volume = (playing[ObjectIdentifier(node)] ?? 1) * volumes.gain(kind) }
        }
        band.volume = volumes.gain(.melody)
        if let song, isOn, engine.isRunning, !band.isPlaying, let sound = learned[song] {
            band.scheduleBuffer(sound, at: nil, options: [.loops, .interrupts])
            band.play()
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
        isBusy = false
        place = nil
        breeze = 0
        sample = 0
        hum(nil)
        mix()
        if !isOnTV { close() }
    }

    private func close() {
        isOn = false
        // 마지막 소리가 끝난 뒤에 끈다.
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            guard let self, !self.isOn else { return }
            for node in [self.wind, self.band, self.thread] + self.melodies + self.effects { node.stop() }
            self.engine.stop()
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }

    /// 거꾸로 셀 때 1초마다 나는 짧은 소리와, 시작할 때 나는 높은 소리.
    func tick() { play(beep, .effect) }
    func go() { play(horn, .effect) }

    func rep(_ number: Int) { play(number % 10 == 0 ? power : coin, .melody) }

    // MARK: 대결

    /// 대결에서 칼이 상대에게 닿는 순간. 크기 1은 보통, 2는 필살기다.
    enum Blow: CaseIterable { case hit, special, fall, arrive }
    private var blows: [Blow: AVAudioPCMBuffer] = [:]
    func blow(_ kind: Blow) { play(blows[kind], .effect, kind == .arrive ? 0.7 : 1) }

    /// 대결하는 세계의 둘레 소리를 깐다. 만드는 데 걸리는 시간이 있어 뒤에서 만든다.
    func enter(_ world: String?) {
        guard world != place else { return }
        place = world
        guard let world else { return blow(0) }
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self else { return }
            let sound = Self.surroundings(world, self.format), made = self.blows.isEmpty ? Blow.allCases.map { ($0, Self.make($0, self.format)) } : []
            DispatchQueue.main.async {
                for (kind, buffer) in made { self.blows[kind] = buffer }
                guard self.place == world, let sound else { return }
                self.wind.stop()
                self.learned["wind"] = self.looped(sound)
                self.blow(0.45)
            }
        }
    }

    private var place: String?

    private static func buffer(_ seconds: Double, _ format: AVAudioFormat, _ wave: (Double, Double) -> Double) -> AVAudioPCMBuffer? {
        let rate = format.sampleRate, count = Int(seconds * rate)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(count)), let out = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = AVAudioFrameCount(count)
        for i in 0..<count { out[i] = Float(tanh(wave(Double(i) / rate, Double.random(in: -1...1)))) }
        return buffer
    }

    private static func make(_ kind: Blow, _ format: AVAudioFormat) -> AVAudioPCMBuffer? {
        var low = 0.0, band = 0.0, phase = 0.0
        let step = 2 * Double.pi / format.sampleRate
        /// 낮은 북소리에 칼바람과 부딪히는 소리를 얹는다.
        func thump(_ t: Double, _ noise: Double, from: Double, to: Double, length: Double, crack: Double) -> Double {
            phase += step * (to + (from - to) * exp(-t * 26))
            low += (noise - low) * 0.35
            band += (low - band) * 0.12
            return sin(phase) * exp(-t / length) * 0.9 + (low - band) * exp(-t * 34) * crack
        }
        switch kind {
        case .hit: return buffer(0.4, format) { thump($0, $1, from: 210, to: 62, length: 0.07, crack: 1.5) }
        case .special: return buffer(1.1, format) { t, n in
            thump(t, n, from: 320, to: 44, length: 0.22, crack: 2.2) + 0.12 * sin(2 * .pi * (880 + 900 * t) * t) * exp(-t * 5)
        }
        case .fall: return buffer(0.9, format) { t, n in
            thump(t, n, from: 150, to: 50, length: 0.12, crack: 1) + 0.16 * sin(2 * .pi * (620 - 330 * t) * t) * exp(-t * 4) * (0.6 + 0.4 * sin(t * 60))
        }
        case .arrive: return buffer(0.6, format) { t, n in
            low += (n - low) * 0.06
            return low * 1.6 * sin(.pi * t / 0.6) + 0.5 * sin(2 * .pi * 58 * t) * exp(-abs(t - 0.38) * 18)
        }
        }
    }

    private static func surroundings(_ world: String, _ format: AVAudioFormat) -> AVAudioPCMBuffer? {
        var a = 0.0, b = 0.0
        return buffer(10, format) { t, n in
            func soft(_ k: Double) -> Double { a += (n - a) * k; b += (a - b) * k; return b }
            /// 정해진 때에 짧게 나는 소리.
            func ping(_ times: [Double], _ length: Double, _ tone: (Double) -> Double) -> Double {
                times.reduce(0) { let u = t - $1; return u > 0 && u < length ? $0 + tone(u) * sin(.pi * u / length) : $0 }
            }
            switch world {
            case "wood":
                return soft(0.05) * (1.4 + 0.7 * sin(t * 0.63)) + ping([1.1, 1.32, 4.6, 4.8, 5.0, 8.2], 0.13) { 0.09 * sin(2 * .pi * (3100 + 900 * sin($0 * 48)) * $0) }
            case "water":
                return soft(0.022) * (4 + 2 * sin(t * 0.63 * 2)) + ping([0.8, 0.95, 3.4, 6.1, 6.2, 6.34, 8.8], 0.09) { 0.12 * sin(2 * .pi * (420 + 5200 * $0) * $0) }
            case "sky": return soft(0.035) * (2.6 + 1.6 * sin(t * 0.63) + 0.5 * sin(t * 1.9))
            case "city":
                return soft(0.02) * 2 + 0.05 * sin(2 * .pi * 55 * t) + 0.03 * sin(2 * .pi * 82.5 * t) * (1 + sin(t * 1.26)) + ping([2.2, 6.6], 1.8) { 0.05 * sin(2 * .pi * (150 + 40 * $0) * $0) }
            default:
                return soft(0.012) * (9 + 4 * sin(t * 1.26)) + (n > 0.9994 ? 0.5 : 0)
            }
        }
    }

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

    /// 가락을 바꾼다. 듣던 음악이 있으면 겹치지 않게 깔지 않는다.
    func hum(_ key: String?) {
        let next = AVAudioSession.sharedInstance().isOtherAudioPlaying ? nil : key
        guard next != song || next != nil && !band.isPlaying else { return }
        song = next
        band.stop()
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
