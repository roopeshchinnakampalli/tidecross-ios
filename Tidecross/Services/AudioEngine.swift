import AVFoundation
import Foundation
import UIKit

enum SoundCue {
    case tap
    case count
    case go
    case gem
    case goldGem
    case shove
    case miss
    case knock
    case crash
    case splash
    case closeCall
    case surge
    case jump
    case land
    case warn
    case win
    case washed
    case upgrade
}

enum HapticStrength {
    case light
    case medium
    case heavy
    case success
    case warning
}

private struct SynthVoice {
    var freq: Float
    var endFreq: Float
    var phase: Float
    var elapsed: Float
    var duration: Float
    var gain: Float
    var isNoise: Bool
}

private final class SynthRenderState {
    let lock = NSLock()
    var sfxEnabled = true
    var musicEnabled = true
    var racing = false
    var rev: Float = 0
    var danger: Float = 0
    var enginePhaseA: Float = 0
    var enginePhaseB: Float = 0
    var surfFilterState: Float = 0
    var rngState: UInt32 = 0x12345678
    var musicClock: Float = 0
    var musicStep: Int = 0
    var voices: [SynthVoice] = []
}

/// 100% native AVAudioEngine procedural sound, coastal music, and Taptic Engine haptics.
@MainActor
final class AudioEngine {
    private let engine = AVAudioEngine()
    private let state = SynthRenderState()
    private var sourceNode: AVAudioSourceNode?
    private var isStarted = false

    private let lightImpact = UIImpactFeedbackGenerator(style: .light)
    private let mediumImpact = UIImpactFeedbackGenerator(style: .medium)
    private let heavyImpact = UIImpactFeedbackGenerator(style: .heavy)
    private let notifier = UINotificationFeedbackGenerator()

    var hapticsEnabled = true

    init() {
        configureSession()
        observeInterruptions()
        setupGraph()
    }

    func applySettings(music: Bool, sfx: Bool, haptics: Bool) {
        hapticsEnabled = haptics
        state.lock.lock()
        state.musicEnabled = music
        state.sfxEnabled = sfx
        state.lock.unlock()
    }

    func startIfNeeded() {
        guard !isStarted else { return }
        configureSession()
        do {
            try engine.start()
            isStarted = true
        } catch {
            // Audio hardware unavailable (e.g., silent simulator environment).
        }
    }

    func setPaused(_ paused: Bool) {
        if paused {
            engine.pause()
            isStarted = false
        } else {
            startIfNeeded()
        }
    }

    func updateFrame(racing: Bool, rev: Float, danger: Float) {
        state.lock.lock()
        state.racing = racing
        state.rev = max(0, min(1.5, rev))
        state.danger = max(0, min(1.0, danger))
        state.lock.unlock()
    }

    func haptic(_ strength: HapticStrength) {
        guard hapticsEnabled else { return }
        switch strength {
        case .light: lightImpact.impactOccurred()
        case .medium: mediumImpact.impactOccurred()
        case .heavy: heavyImpact.impactOccurred()
        case .success: notifier.notificationOccurred(.success)
        case .warning: notifier.notificationOccurred(.warning)
        }
    }

    func play(_ cue: SoundCue) {
        startIfNeeded()
        state.lock.lock()
        defer { state.lock.unlock() }
        guard state.sfxEnabled else { return }

        func tone(_ f0: Float, _ f1: Float? = nil, dur: Float, gain: Float) {
            state.voices.append(SynthVoice(freq: f0, endFreq: f1 ?? f0, phase: 0, elapsed: 0, duration: dur, gain: gain, isNoise: false))
        }
        func noise(dur: Float, gain: Float) {
            state.voices.append(SynthVoice(freq: 0, endFreq: 0, phase: 0, elapsed: 0, duration: dur, gain: gain, isNoise: true))
        }

        switch cue {
        case .tap:
            tone(660, 740, dur: 0.06, gain: 0.14)
        case .count:
            tone(440, 440, dur: 0.16, gain: 0.28)
        case .go:
            tone(523.25, 523.25, dur: 0.28, gain: 0.25)
            tone(659.25, 659.25, dur: 0.28, gain: 0.22)
            tone(783.99, 783.99, dur: 0.34, gain: 0.24)
        case .gem:
            tone(987.77, 1318.51, dur: 0.14, gain: 0.22)
        case .goldGem:
            tone(1046.5, 1567.98, dur: 0.22, gain: 0.26)
            tone(1318.5, 2093.0, dur: 0.26, gain: 0.20)
        case .shove:
            tone(210, 58, dur: 0.14, gain: 0.34)
            noise(dur: 0.08, gain: 0.16)
        case .miss:
            noise(dur: 0.10, gain: 0.10)
        case .knock:
            tone(190, 48, dur: 0.20, gain: 0.36)
            tone(660, 880, dur: 0.22, gain: 0.22)
            noise(dur: 0.22, gain: 0.18)
        case .crash:
            tone(240, 42, dur: 0.26, gain: 0.40)
            noise(dur: 0.32, gain: 0.28)
        case .splash:
            noise(dur: 0.22, gain: 0.16)
        case .closeCall:
            tone(540, 1180, dur: 0.14, gain: 0.16)
        case .surge:
            tone(280, 740, dur: 0.38, gain: 0.22)
            noise(dur: 0.42, gain: 0.18)
        case .jump:
            tone(320, 620, dur: 0.16, gain: 0.16)
        case .land:
            tone(150, 55, dur: 0.14, gain: 0.26)
        case .warn:
            tone(784, 784, dur: 0.12, gain: 0.22)
        case .win:
            tone(587.33, 587.33, dur: 0.38, gain: 0.22)
            tone(739.99, 739.99, dur: 0.44, gain: 0.22)
            tone(880.00, 880.00, dur: 0.52, gain: 0.24)
        case .washed:
            noise(dur: 0.95, gain: 0.32)
            tone(160, 52, dur: 0.60, gain: 0.22)
        case .upgrade:
            tone(523.25, 783.99, dur: 0.18, gain: 0.22)
            tone(783.99, 1046.5, dur: 0.26, gain: 0.22)
        }

        if state.voices.count > 24 {
            state.voices.removeFirst(state.voices.count - 24)
        }
    }

    private func configureSession() {
        DispatchQueue.global(qos: .userInitiated).async {
            let session = AVAudioSession.sharedInstance()
            try? session.setCategory(.ambient, options: [.mixWithOthers])
            try? session.setActive(true)
        }
    }

    private func observeInterruptions() {
        NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            guard let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                  let type = AVAudioSession.InterruptionType(rawValue: raw) else { return }
            Task { @MainActor in
                guard let self else { return }
                if type == .ended {
                    self.configureSession()
                    self.startIfNeeded()
                }
            }
        }
    }

    private func setupGraph() {
        let format = engine.outputNode.inputFormat(forBus: 0)
        let sampleRate = Float(format.sampleRate > 0 ? format.sampleRate : 44_100)
        let renderFormat = AVAudioFormat(standardFormatWithSampleRate: Double(sampleRate), channels: 1) ?? format
        let shared = self.state

        let melody: [Int] = [74, 0, 69, 72, 0, 69, 67, 0, 65, 0, 67, 69, 0, 0, 62, 0]
        let bass: [Int] = [38, 38, 45, 43, 36, 36, 43, 41]

        let node = AVAudioSourceNode(format: renderFormat) { _, _, frameCount, audioBufferList -> OSStatus in
            let abl = UnsafeMutableAudioBufferListPointer(audioBufferList)
            let dt = 1.0 / sampleRate

            shared.lock.lock()
            let sfxOn = shared.sfxEnabled
            let musicOn = shared.musicEnabled
            let racing = shared.racing
            let rev = shared.rev
            let danger = shared.danger
            shared.lock.unlock()

            for frame in 0..<Int(frameCount) {
                var sample: Float = 0

                // PRNG white noise
                shared.rngState = shared.rngState &* 1664525 &+ 1013904223
                let white = (Float(shared.rngState >> 9) / Float(1 << 23)) * 2.0 - 1.0

                // Continuous surf roar (scales up as chasing wave closes in)
                if sfxOn {
                    let cutoff = min(0.35, (320 + danger * 680) / sampleRate)
                    shared.surfFilterState += cutoff * (white - shared.surfFilterState)
                    let surfAmp: Float = racing ? (0.04 + danger * 0.24) : 0.028
                    sample += shared.surfFilterState * surfAmp
                }

                // Continuous motorbike engine synth while racing
                if sfxOn && racing {
                    let baseFreq = 50 + rev * 86
                    shared.enginePhaseA += baseFreq * dt
                    if shared.enginePhaseA >= 1 { shared.enginePhaseA -= 1 }
                    shared.enginePhaseB += (baseFreq * 0.503) * dt
                    if shared.enginePhaseB >= 1 { shared.enginePhaseB -= 1 }
                    let saw = shared.enginePhaseA * 2 - 1
                    let sub: Float = shared.enginePhaseB < 0.5 ? 0.6 : -0.6
                    let amp = 0.045 + rev * 0.045
                    sample += (saw * 0.55 + sub * 0.45) * amp
                }

                // Coastal chiptune-marimba music pulse
                if musicOn {
                    let bpm: Float = racing ? (130 + danger * 14) : 94
                    let stepLen = 60.0 / bpm * 0.5
                    shared.musicClock += dt
                    if shared.musicClock >= stepLen {
                        shared.musicClock -= stepLen
                        let idx = shared.musicStep
                        shared.musicStep += 1
                        let note = melody[idx % melody.count]
                        shared.lock.lock()
                        if note > 0 {
                            let hz = 440.0 * powf(2.0, Float(note - 69) / 12.0)
                            shared.voices.append(SynthVoice(freq: hz, endFreq: hz, phase: 0, elapsed: 0, duration: 0.20, gain: 0.065, isNoise: false))
                        }
                        if idx % 4 == 0 {
                            let bNote = bass[(idx / 4) % bass.count]
                            let bHz = 440.0 * powf(2.0, Float(bNote - 69) / 12.0)
                            shared.voices.append(SynthVoice(freq: bHz, endFreq: bHz, phase: 0, elapsed: 0, duration: 0.26, gain: 0.085, isNoise: false))
                        }
                        shared.lock.unlock()
                    }
                }

                // Mix active one-shot voices
                shared.lock.lock()
                var i = shared.voices.count - 1
                while i >= 0 {
                    var v = shared.voices[i]
                    v.elapsed += dt
                    if v.elapsed >= v.duration {
                        shared.voices.remove(at: i)
                    } else {
                        let t = v.elapsed / v.duration
                        let env = (1 - t) * (1 - t)
                        if v.isNoise {
                            sample += white * v.gain * env
                        } else {
                            let curFreq = v.freq + (v.endFreq - v.freq) * t
                            v.phase += curFreq * dt
                            if v.phase >= 1 { v.phase -= 1 }
                            sample += sinf(v.phase * 2 * .pi) * v.gain * env
                        }
                        shared.voices[i] = v
                    }
                    i -= 1
                }
                shared.lock.unlock()

                let clamped = max(-0.85, min(0.85, sample))
                for buf in abl {
                    let ptr = buf.mData?.assumingMemoryBound(to: Float.self)
                    ptr?[frame] = clamped
                }
            }
            return noErr
        }

        self.sourceNode = node
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: renderFormat)
    }
}
