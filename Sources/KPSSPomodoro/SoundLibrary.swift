import Foundation
import AVFoundation
import AppKit

/// Plays either a macOS system sound (NSSound) or one of our procedurally
/// synthesized chimes. Custom sounds are generated once at startup and cached
/// as AVAudioPCMBuffer for zero-latency playback.
@MainActor
final class SoundLibrary {
    static let shared = SoundLibrary()

    /// macOS built-in sounds that ship with the OS.
    static let systemSounds = [
        "Glass", "Ping", "Pop", "Tink", "Purr",
        "Bottle", "Blow", "Frog", "Funk", "Hero",
        "Morse", "Sosumi", "Submarine", "Basso"
    ]

    /// Our synthesized additions — friendlier, calmer choices designed for
    /// long study sessions.
    static let customSounds = [
        "Zil",           // soft resonant bell
        "Zen",           // low singing-bowl swell
        "Chime",         // three-note ascending chime
        "Dijital",       // gentle two-tone notification
        "Ahşap",         // warm wooden hit (marimba)
        "Kristal",       // shimmering crystal ping
        "Gong"           // slow deep gong
    ]

    /// Combined list shown in the settings picker (custom first — they're the
    /// nicer ones).
    static var allSounds: [String] { customSounds + systemSounds }

    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private var buffers: [String: AVAudioPCMBuffer] = [:]
    private let format: AVAudioFormat

    private init() {
        self.format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        do { try engine.start() } catch { NSLog("SoundLibrary engine start failed: \(error)") }
        prewarmCustomBuffers()
    }

    // MARK: - Public API

    func play(_ name: String, volume: Float) {
        if Self.customSounds.contains(name) {
            playCustom(name, volume: volume)
        } else {
            if let s = NSSound(named: NSSound.Name(name)) {
                s.volume = volume
                s.play()
            }
        }
    }

    // MARK: - Custom playback

    private func playCustom(_ name: String, volume: Float) {
        guard let buffer = buffers[name] else { return }
        engine.mainMixerNode.outputVolume = max(0, min(1, volume))
        // Interrupt any in-flight sound so previews don't stack.
        player.stop()
        player.scheduleBuffer(buffer, at: nil, options: [.interrupts], completionHandler: nil)
        if !engine.isRunning {
            try? engine.start()
        }
        player.play()
    }

    private func prewarmCustomBuffers() {
        buffers["Zil"]     = synthesizeBell(fundamental: 660, duration: 1.4, harmonics: [1.0, 2.02, 3.01], decay: 3.5)
        buffers["Zen"]     = synthesizeBell(fundamental: 220, duration: 2.4, harmonics: [1.0, 2.0, 3.2, 4.5], decay: 1.4)
        buffers["Chime"]   = synthesizeChime(notes: [523.25, 659.25, 783.99], noteDuration: 0.55, gap: 0.05)
        buffers["Dijital"] = synthesizeChime(notes: [880, 660], noteDuration: 0.18, gap: 0.02, timbre: .sine, decay: 12)
        buffers["Ahşap"]   = synthesizeWood(fundamental: 494, duration: 0.6)
        buffers["Kristal"] = synthesizeBell(fundamental: 1046.5, duration: 1.6, harmonics: [1.0, 2.76, 5.4, 8.93], decay: 3.0)
        buffers["Gong"]    = synthesizeBell(fundamental: 165, duration: 3.0, harmonics: [1.0, 1.5, 2.4, 3.7, 5.1], decay: 1.1)
    }

    // MARK: - Synthesis primitives

    private enum Timbre { case sine, triangle }

    /// Bell-like tone: sum of inharmonic partials with exponential decay.
    private func synthesizeBell(fundamental f0: Float,
                                duration: Float,
                                harmonics: [Float],
                                decay: Float) -> AVAudioPCMBuffer {
        let sampleRate = Float(format.sampleRate)
        let frameCount = AVAudioFrameCount(sampleRate * duration)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount)!
        buffer.frameLength = frameCount
        let samples = buffer.floatChannelData![0]

        let twoPi = Float.pi * 2
        for i in 0..<Int(frameCount) {
            let t = Float(i) / sampleRate
            var s: Float = 0
            for (idx, h) in harmonics.enumerated() {
                let partialDecay = expf(-decay * t * (1 + Float(idx) * 0.35))
                s += (1.0 / Float(idx + 1)) * sinf(twoPi * f0 * h * t) * partialDecay
            }
            // Soft attack (first 5ms) to avoid a click
            let attackLen: Float = 0.005
            let attack = min(1.0, t / attackLen)
            samples[i] = s * 0.35 * attack
        }
        return buffer
    }

    /// Sequence of notes played back-to-back with brief gaps.
    private func synthesizeChime(notes: [Float],
                                 noteDuration: Float,
                                 gap: Float,
                                 timbre: Timbre = .triangle,
                                 decay: Float = 4.5) -> AVAudioPCMBuffer {
        let sampleRate = Float(format.sampleRate)
        let noteFrames = Int(sampleRate * noteDuration)
        let gapFrames = Int(sampleRate * gap)
        let totalFrames = notes.count * (noteFrames + gapFrames)
        let buffer = AVAudioPCMBuffer(pcmFormat: format,
                                      frameCapacity: AVAudioFrameCount(totalFrames))!
        buffer.frameLength = AVAudioFrameCount(totalFrames)
        let samples = buffer.floatChannelData![0]

        // Zero-fill (Swift buffer starts uninitialized).
        for i in 0..<totalFrames { samples[i] = 0 }

        let twoPi = Float.pi * 2
        var cursor = 0
        for freq in notes {
            for i in 0..<noteFrames {
                let t = Float(i) / sampleRate
                let env = expf(-decay * t)
                let phase = twoPi * freq * t
                let wave: Float
                switch timbre {
                case .sine:     wave = sinf(phase)
                case .triangle: wave = triangleWave(phase: phase)
                }
                let attackLen: Float = 0.006
                let attack = min(1.0, t / attackLen)
                samples[cursor + i] += wave * env * 0.32 * attack
            }
            cursor += noteFrames + gapFrames
        }
        return buffer
    }

    /// Warm marimba-like percussive tone: quick attack + fast decay + short body.
    private func synthesizeWood(fundamental f0: Float, duration: Float) -> AVAudioPCMBuffer {
        let sampleRate = Float(format.sampleRate)
        let frameCount = AVAudioFrameCount(sampleRate * duration)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount)!
        buffer.frameLength = frameCount
        let samples = buffer.floatChannelData![0]

        let twoPi = Float.pi * 2
        for i in 0..<Int(frameCount) {
            let t = Float(i) / sampleRate
            // Fast decay envelope for percussive feel
            let env = expf(-7.5 * t)
            let fundamental = sinf(twoPi * f0 * t)
            let overtone1 = 0.5 * sinf(twoPi * f0 * 4.0 * t) * expf(-14 * t)
            let overtone2 = 0.25 * sinf(twoPi * f0 * 9.2 * t) * expf(-20 * t)
            let attackLen: Float = 0.003
            let attack = min(1.0, t / attackLen)
            samples[i] = (fundamental + overtone1 + overtone2) * env * 0.4 * attack
        }
        return buffer
    }

    private func triangleWave(phase: Float) -> Float {
        let x = phase.truncatingRemainder(dividingBy: 2 * .pi) / (2 * .pi)
        return 2.0 * abs(2.0 * (x - floor(x + 0.5))) - 1.0
    }
}
