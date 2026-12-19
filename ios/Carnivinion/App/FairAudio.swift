import AVFoundation
import os

/// The web app's sounds and fair music, synthesized live like its Web Audio code (index.html "sound" and "fair music"):
/// wooden knocks for switches, a paper flick for cards, a tin clink, beeps, the fanfare and the jig.
/// Plays as ambient audio, so it mixes with other apps and keeps quiet with the silent switch.
@MainActor
final class FairAudio {
    static let shared = FairAudio()

    enum Sound { case wood(on: Bool), card, tin, tap }

    /// Mirrors of the settings, kept by `RootView`.
    var soundOn = true
    var musicOn = false {
        didSet { if musicOn != oldValue { updateMusic() } }
    }
    var volume = 0.65 {
        didSet { if volume != oldValue { updateMusic() } }
    }

    private var engine = AVAudioEngine()
    /// Starting the engine and the audio session waits on the audio server, a long moment on a phone: it runs
    /// here, never on the main thread, and a sound asked for meanwhile plays once it is up (#79).
    private let queue = DispatchQueue(label: "carnivinion.audio", qos: .userInitiated)
    /// Running, or being started on `queue`.
    private var live = false
    /// The engine that has its source node; read and written only on `queue`.
    private nonisolated(unsafe) static var sourced: ObjectIdentifier?
    private let shared = OSAllocatedUnfairLock(initialState: AudioShared())
    private var idleCheck: Task<Void, Never>?

    /// Starts again after a call or Siri, a new headphone route, or a reset of the media services.
    private init() {
        let center = NotificationCenter.default
        center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { note in
            let ended = (note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt) == AVAudioSession.InterruptionType.ended.rawValue
            MainActor.assumeIsolated { if ended { FairAudio.shared.live = false; FairAudio.shared.resume() } }   // the system stopped it
        }
        center.addObserver(forName: .AVAudioEngineConfigurationChange, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { FairAudio.shared.live = false; FairAudio.shared.resume() }
        }
        center.addObserver(forName: AVAudioSession.mediaServicesWereResetNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { FairAudio.shared.rebuild() }
        }
    }

    // MARK: sounds

    func play(_ sound: Sound) {
        guard soundOn else { return }
        let jitter = 1 + Double.random(in: -0.06...0.06)
        switch sound {
        case .wood(let on):
            add(Voice(wave: .noise, length: 0.08, gain: 0.55, decay: 0.07,
                      filter: .band, cutoff: (on ? 1500 : 1100) * jitter, q: 4))
            add(Voice(wave: .triangle, length: 0.1, freq: (on ? 520 : 400) * jitter, freqEnd: (on ? 360 : 280) * jitter,
                      freqRamp: 0.06, gain: 0.22, decay: 0.09, filter: .low, cutoff: 1400))
        case .card:
            add(Voice(wave: .noise, length: 0.15, gain: 0.35, decay: 0.14,
                      filter: .high, cutoff: 3800, cutoffEnd: 900, cutoffRamp: 0.12))
        case .tin:
            for (index, freq) in [2150.0, 3420, 5100].enumerated() {
                add(Voice(wave: .sine, length: 0.4, freq: freq * (1 + Double.random(in: -0.015...0.015)),
                          gain: 0.09 / Float(index + 1), decay: 0.35 - Double(index) * 0.08, floor: 0.0005))
            }
        case .tap:
            add(Voice(wave: .sine, length: 0.13, freq: 260, freqEnd: 140, freqRamp: 0.09, gain: 0.3, decay: 0.12,
                      filter: .low, cutoff: 900))
        }
    }

    /// Web `beep`: a short tone, square unless told otherwise.
    func beep(_ freq: Double = 1400, length: Double = 0.03, volume: Float = 0.08, wave: Voice.Wave = .square, delay: Double = 0) {
        guard soundOn else { return }
        add(Voice(wave: wave, length: length + 0.02, freq: freq, gain: volume, decay: length, floor: 0.0001), delay: delay)
    }

    /// Four rising notes when a moment ends well.
    func fanfare(delay: Double = 0) {
        for (index, freq) in [523.0, 659, 784, 1047].enumerated() {
            beep(freq, length: 0.16, volume: 0.07, wave: .triangle, delay: delay + Double(index) * 0.09)
        }
    }

    private func add(_ voice: Voice, delay: Double = 0) {
        guard start() else { return }
        shared.withLock { $0.pending.append((voice, delay)) }
        pauseWhenQuiet(after: delay + voice.length)
    }

    /// Pauses the engine once nothing sounds and the music is off, to save the battery; the next sound starts it again.
    private func pauseWhenQuiet(after seconds: Double) {
        idleCheck?.cancel()
        idleCheck = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds + 20))
            guard let self, !Task.isCancelled, !musicOn, shared.withLock({ $0.idle && $0.pending.isEmpty }) else { return }
            pause()
        }
    }

    // MARK: music

    private func updateMusic() {
        if musicOn && !start() { return }
        let target = musicOn ? Float(0.5 * volume) : 0
        shared.withLock { $0.musicTarget = target }
        if !musicOn { pauseWhenQuiet(after: 1) }
    }

    /// After an interruption or a route change the engine has stopped; the music plays on, sounds start it themselves.
    private func resume() {
        if musicOn { updateMusic() }
    }

    /// The media services restarted: every engine and node is gone, so both are made anew.
    private func rebuild() {
        engine = AVAudioEngine()
        live = false
        queue.async { Self.sourced = nil }   // a new engine can reuse the old one's address: it gets its source
        resume()
    }

    /// The app went to the background (false) or came back (true).
    func setActive(_ active: Bool) {
        if active {
            if musicOn { updateMusic() }
        } else if live {
            pause()
        }
    }

    // MARK: engine

    /// Made outside the main actor: the block runs on the audio thread.
    private nonisolated static func sourceNode(_ renderer: Renderer, format: AVAudioFormat) -> AVAudioSourceNode {
        AVAudioSourceNode(format: format) { silence, _, frames, buffers in
            renderer.render(frames: Int(frames), into: buffers, silence: silence)
        }
    }

    @discardableResult private func start() -> Bool {
        if live { return true }
        live = true
        nonisolated(unsafe) let engine = engine
        let shared = shared
        queue.async {
            if Self.sourced != ObjectIdentifier(engine) {   // a new engine: give it its source once
                Self.sourced = ObjectIdentifier(engine)
                try? AVAudioSession.sharedInstance().setCategory(.ambient)
                var rate = engine.outputNode.outputFormat(forBus: 0).sampleRate
                if rate <= 0 { rate = 44_100 }
                guard let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1) else { return }
                let node = Self.sourceNode(Renderer(rate: rate, shared: shared), format: format)
                engine.attach(node)
                engine.connect(node, to: engine.mainMixerNode, format: format)
            }
            try? AVAudioSession.sharedInstance().setActive(true)
            if (try? engine.start()) == nil {
                shared.withLock { $0.pending.removeAll() }   // taps during a call do not all sound at once later
                Task { @MainActor in FairAudio.shared.live = false }   // the next sound tries again
            }
        }
        return true
    }

    private func pause() {
        live = false
        nonisolated(unsafe) let engine = engine
        queue.async { engine.pause() }
    }
}

/// What the main thread hands to the render thread.
private struct AudioShared {
    var pending: [(Voice, delay: Double)] = []
    var musicTarget: Float = 0
    /// Nothing sounded in the last render.
    var idle = true
}

// MARK: - render thread

/// One sound: an oscillator (with a quiet square under it, for the pipe), a pitch glide, vibrato, a filter with a sweep,
/// and a gain that rises, holds and falls – exponentially like the web's ramps, or linearly.
struct Voice {
    enum Wave { case sine, triangle, square, saw, noise }
    enum Filter { case none, low, high, band }

    var wave: Wave
    var length: Double
    var freq = 440.0
    var freqEnd: Double?
    var freqRamp = 0.0
    var square: Float = 0
    var vibratoRate = 0.0
    var vibratoDepth = 0.0
    var gain: Float
    var attack = 0.0
    var hold = 0.0
    var decay: Double
    var floor: Float = 0.001
    var linear = false
    var filter = Filter.none
    var cutoff = 1000.0
    var cutoffEnd: Double?
    var cutoffRamp = 0.0
    var q = 0.707
    var music = false

    // running state, in samples
    fileprivate var start = 0
    fileprivate var phase = 0.0
    fileprivate var squarePhase = 0.0
    fileprivate var vibratoPhase = 0.0
    fileprivate var coefficients = Biquad()
    fileprivate var x1: Float = 0, x2: Float = 0, y1: Float = 0, y2: Float = 0
}

private struct Biquad {
    var b0: Float = 1, b1: Float = 0, b2: Float = 0, a1: Float = 0, a2: Float = 0

    /// Audio EQ Cookbook coefficients, like Web Audio's BiquadFilterNode.
    init() {}
    init(_ kind: Voice.Filter, freq: Double, q: Double, rate: Double) {
        let w = 2 * Double.pi * min(freq, rate * 0.45) / rate
        let alpha = sin(w) / (2 * q), c = cos(w), a0 = 1 + alpha
        switch kind {
        case .none: return
        case .low: (b0, b1, b2) = (Float((1 - c) / 2 / a0), Float((1 - c) / a0), Float((1 - c) / 2 / a0))
        case .high: (b0, b1, b2) = (Float((1 + c) / 2 / a0), Float(-(1 + c) / a0), Float((1 + c) / 2 / a0))
        case .band: (b0, b1, b2) = (Float(alpha / a0), 0, Float(-alpha / a0))
        }
        a1 = Float(-2 * c / a0)
        a2 = Float((1 - alpha) / a0)
    }
}

/// Lives on the audio thread: mixes the voices, and plays the jig a quarter second ahead like the web's scheduler.
private final class Renderer: @unchecked Sendable {
    let rate: Double
    let shared: OSAllocatedUnfairLock<AudioShared>
    var voices: [Voice] = []
    var incoming: [(Voice, delay: Double)] = []
    var now = 0
    var seed: UInt32 = 22_222
    var musicGain: Float = 0
    var musicTarget: Float = 0
    var step = 0
    var nextStep = -1

    init(rate: Double, shared: OSAllocatedUnfairLock<AudioShared>) {
        self.rate = rate
        self.shared = shared
        voices.reserveCapacity(128)
        incoming.reserveCapacity(32)
    }

    func samples(_ seconds: Double) -> Int { Int(seconds * rate) }

    func render(frames: Int, into buffers: UnsafeMutablePointer<AudioBufferList>, silence: UnsafeMutablePointer<ObjCBool>) -> OSStatus {
        shared.withLock { state in
            state.idle = voices.isEmpty && state.pending.isEmpty
            swap(&incoming, &state.pending)
            musicTarget = state.musicTarget
        }
        for (voice, delay) in incoming { schedule(voice, at: now + samples(delay)) }
        incoming.removeAll(keepingCapacity: true)
        sequence(until: now + frames)

        let list = UnsafeMutableAudioBufferListPointer(buffers)
        guard let out = list.first?.mData?.assumingMemoryBound(to: Float.self) else { return noErr }
        let fade: Float = musicTarget > musicGain ? 1 / Float(1.2 * rate) : 1 / Float(0.5 * rate)
        for frame in 0..<frames {
            if musicGain < musicTarget { musicGain = min(musicTarget, musicGain + fade) }
            if musicGain > musicTarget { musicGain = max(musicTarget, musicGain - fade) }
            var effects: Float = 0, music: Float = 0
            for index in voices.indices where voices[index].start <= now + frame {
                let value = next(&voices[index], at: now + frame - voices[index].start)
                if voices[index].music { music += value } else { effects += value }
            }
            out[frame] = max(-1, min(1, effects + music * musicGain))
        }
        now += frames
        voices.removeAll { Double(now - $0.start) / rate > $0.length }  // the drones last forever: length is infinite
        if musicTarget == 0 && musicGain == 0 {
            voices.removeAll { $0.music }
            nextStep = -1
        }
        for buffer in list.dropFirst() {
            buffer.mData?.copyMemory(from: out, byteCount: Int(buffer.mDataByteSize))
        }
        silence.pointee = ObjCBool(voices.isEmpty)
        return noErr
    }

    private func schedule(_ voice: Voice, at start: Int) {
        var voice = voice
        voice.start = start
        voice.coefficients = Biquad(voice.filter, freq: voice.cutoff, q: voice.q, rate: rate)
        voices.append(voice)
    }

    private func random() -> Float {
        seed = seed &* 1_664_525 &+ 1_013_904_223
        return Float(seed >> 8) / Float(1 << 23) - 1
    }

    /// One sample of one voice, `elapsed` samples after it began.
    private func next(_ voice: inout Voice, at elapsed: Int) -> Float {
        let t = Double(elapsed) / rate
        var freq = voice.freq
        if let end = voice.freqEnd, voice.freqRamp > 0 {
            freq *= pow(end / voice.freq, min(t, voice.freqRamp) / voice.freqRamp)
        }
        if voice.vibratoRate > 0 {
            voice.vibratoPhase += voice.vibratoRate / rate
            freq += voice.vibratoDepth * sin(2 * .pi * voice.vibratoPhase)
        }
        voice.phase = (voice.phase + freq / rate).truncatingRemainder(dividingBy: 1)
        var value: Float
        switch voice.wave {
        case .sine: value = Float(sin(2 * .pi * voice.phase))
        case .triangle: value = Float(1 - 4 * abs(voice.phase - 0.5))
        case .square: value = voice.phase < 0.5 ? 1 : -1
        case .saw: value = Float(2 * voice.phase - 1)
        case .noise: value = random()
        }
        if voice.square > 0 {
            value += voice.square * (voice.phase < 0.5 ? 1 : -1)
        }

        if voice.filter != .none {
            if let end = voice.cutoffEnd, voice.cutoffRamp > 0, t <= voice.cutoffRamp, elapsed % 32 == 0 {
                let cutoff = voice.cutoff * pow(end / voice.cutoff, t / voice.cutoffRamp)
                voice.coefficients = Biquad(voice.filter, freq: cutoff, q: voice.q, rate: rate)
            }
            let c = voice.coefficients
            let y = c.b0 * value + c.b1 * voice.x1 + c.b2 * voice.x2 - c.a1 * voice.y1 - c.a2 * voice.y2
            voice.x2 = voice.x1; voice.x1 = value
            voice.y2 = voice.y1; voice.y1 = y
            value = y
        }
        return value * envelope(voice, t)
    }

    private func envelope(_ voice: Voice, _ t: Double) -> Float {
        if t < voice.attack { return voice.gain * Float(t / voice.attack) }
        if t < voice.hold { return voice.gain }
        let into = t - max(voice.attack, voice.hold)
        guard voice.decay > 0 else { return voice.gain }
        if into >= voice.decay { return voice.linear ? 0 : voice.floor }
        let share = into / voice.decay
        if voice.linear { return voice.gain * Float(1 - share) }
        return voice.gain * Float(pow(Double(voice.floor / voice.gain), share))
    }

    // MARK: the jig

    private func sequence(until end: Int) {
        guard musicTarget > 0 else { return }
        if nextStep < 0 {
            step = 0
            nextStep = now + samples(0.15)
            voices.removeAll { $0.music }
            for root in ["D3", "A3"] {
                schedule(Voice(wave: .saw, length: .infinity, freq: FairTune.frequency(root), gain: 0.035, decay: 0,
                               filter: .low, cutoff: 700, music: true), at: now)
            }
        }
        while nextStep < end + samples(0.25) {
            let eighth = step % FairTune.length
            if let (freq, length) = FairTune.notes[eighth] { pipe(freq, length) }
            switch eighth % 6 {
            case 0:
                drum(strong: true)
                pluck(FairTune.roots[eighth / 6])
            case 3: drum(strong: false)
            case 2, 5: jingle()
            default: break
            }
            step += 1
            nextStep += samples(FairTune.eighth)
        }
    }

    private func pipe(_ freq: Double, _ eighths: Int) {
        let length = Double(eighths) * FairTune.eighth
        schedule(Voice(wave: .triangle, length: length + 0.05, freq: freq, square: 0.18, vibratoRate: 5.6, vibratoDepth: freq * 0.006,
                       gain: 0.15, attack: 0.02, hold: length * 0.7, decay: length * 0.25, linear: true,
                       filter: .low, cutoff: 2600, music: true), at: nextStep)
    }

    private func pluck(_ freq: Double) {
        schedule(Voice(wave: .saw, length: 1, freq: freq, gain: 0.12, decay: 0.9,
                       filter: .low, cutoff: 1800, cutoffEnd: 300, cutoffRamp: 0.5, music: true), at: nextStep)
    }

    private func drum(strong: Bool) {
        schedule(Voice(wave: .sine, length: 0.3, freq: strong ? 120 : 150, freqEnd: 55, freqRamp: 0.18,
                       gain: strong ? 0.35 : 0.2, decay: 0.25, music: true), at: nextStep)
    }

    private func jingle() {
        schedule(Voice(wave: .noise, length: 0.15, gain: 0.06, decay: 0.12, filter: .high, cutoff: 6000, music: true), at: nextStep)
    }
}
