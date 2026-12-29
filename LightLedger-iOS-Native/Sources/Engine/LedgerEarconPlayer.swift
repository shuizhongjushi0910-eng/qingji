import AVFoundation
import Foundation

/// Exact 1:1 Swift PCM synthesizer ported from Android LedgerEarcon.java (44.1 kHz crystal-halo earcons).
public enum LedgerEarconSynth {
    public static let sampleRate: Double = 44_100
    public static let keys: [Double] = [659.255, 739.989, 830.609, 987.767, 1108.731]

    public static func selection(index: Int) -> [Float] {
        let idx = ((index % keys.count) + keys.count) % keys.count
        let freq = keys[idx]
        let count = Int((0.115 * sampleRate).rounded())
        var buf = [Double](repeating: 0, count: count)
        for i in 0..<count {
            let t = Double(i) / sampleRate
            let thump = 0.24 * sin(2.0 * .pi * (220.0 * t - 38.0 * t * t)) * exp(-190.0 * t)
            let fm = fmGlassVoice(t: t, freq: freq, modRatio: 2.0, modIndex: 0.85, decay: 29.0, attackTime: 0.0025)
            let air = 0.14 * sin(2.0 * .pi * freq * 2.0 * t) * exp(-42.0 * t)
            buf[i] = thump + 0.82 * fm + air
        }
        return finalize(&buf, targetPeak: 0.26, tailSeconds: 0.018)
    }

    public static func typeSwitch(income: Bool) -> [Float] {
        let count = Int((0.220 * sampleRate).rounded())
        var buf = [Double](repeating: 0, count: count)
        let f1 = income ? 739.989 : 880.0
        let f2 = income ? 1108.731 : 659.255
        let split = 0.048
        for i in 0..<count {
            let t = Double(i) / sampleRate
            let v1 = 0.72 * fmGlassVoice(t: t, freq: f1, modRatio: 2.0, modIndex: 1.05, decay: 22.0, attackTime: 0.0030)
            var v2 = 0.0
            if t >= split {
                let t2 = t - split
                v2 = 0.96 * fmGlassVoice(t: t2, freq: f2, modRatio: 2.756, modIndex: 0.90, decay: 17.0, attackTime: 0.0030)
                    + 0.20 * sin(2.0 * .pi * (f2 + 2.8) * t2) * exp(-15.0 * t2)
            }
            buf[i] = v1 + v2
        }
        return finalize(&buf, targetPeak: 0.28, tailSeconds: 0.024)
    }

    public static func completion() -> [Float] {
        let count = Int((0.680 * sampleRate).rounded())
        var buf = [Double](repeating: 0, count: count)
        for i in 0..<count {
            let t = Double(i) / sampleRate
            var s = 0.0
            if t < 0.090 {
                let subA = cosineAttack(t, 0.0030)
                let subP = 2.0 * .pi * (58.0 * t + (90.0 / 34.0) * (1.0 - exp(-34.0 * t)))
                s += 0.56 * subA * sin(subP) * exp(-36.0 * t)
            }
            s += 0.28 * fmGlassVoice(t: t - 0.003, freq: 1318.510, modRatio: 2.756, modIndex: 1.65, decay: 38.0, attackTime: 0.0020)
            s += 0.62 * fmGlassVoice(t: t - 0.008, freq: 659.255, modRatio: 2.0, modIndex: 0.95, decay: 10.5, attackTime: 0.0040)
            s += 0.80 * fmGlassVoice(t: t - 0.064, freq: 987.767, modRatio: 2.0, modIndex: 1.10, decay: 9.2, attackTime: 0.0038)
            let tOct = t - 0.128
            if tOct >= 0.0 {
                s += 0.88 * fmGlassVoice(t: tOct, freq: 1318.510, modRatio: 2.0, modIndex: 1.20, decay: 6.8, attackTime: 0.0042)
                s += 0.34 * cosineAttack(tOct, 0.010) * sin(2.0 * .pi * 1322.110 * tOct) * exp(-6.2 * tOct)
            }
            let tThird = t - 0.168
            if tThird >= 0.0 {
                s += 0.32 * cosineAttack(tThird, 0.008) * sin(2.0 * .pi * 1661.219 * tThird) * exp(-7.4 * tThird)
            }
            let tHalo = t - 0.198
            if tHalo >= 0.0 {
                s += 0.22 * cosineAttack(tHalo, 0.014) * sin(2.0 * .pi * 1975.533 * tHalo) * exp(-8.2 * tHalo)
            }
            buf[i] = s
        }
        return finalize(&buf, targetPeak: 0.42, tailSeconds: 0.042)
    }

    private static func fmGlassVoice(t: Double, freq: Double, modRatio: Double,
                                     modIndex: Double, decay: Double, attackTime: Double) -> Double {
        guard t >= 0 else { return 0 }
        let attack = cosineAttack(t, attackTime)
        let env = exp(-decay * t)
        let modEnv = exp(-decay * 2.8 * t)
        let mod = modIndex * modEnv * sin(2.0 * .pi * freq * modRatio * t)
        let carrier = sin(2.0 * .pi * freq * t + mod)
        let harmonic2 = 0.20 * sin(2.0 * .pi * freq * 2.0 * t) * exp(-decay * 1.55 * t)
        return attack * (carrier * env + harmonic2)
    }

    private static func cosineAttack(_ t: Double, _ attackTime: Double) -> Double {
        if t <= 0 { return 0 }
        if t >= attackTime { return 1 }
        return 0.5 * (1.0 - cos(.pi * t / attackTime))
    }

    private static func finalize(_ buf: inout [Double], targetPeak: Double, tailSeconds: Double) -> [Float] {
        let count = buf.count
        guard count > 2 else { return [Float](repeating: 0, count: count) }
        let fadeIn = 0.002 * sampleRate
        let tail = tailSeconds * sampleRate
        var sum = 0.0
        for i in 0..<count {
            let inEnv = Double(i) < fadeIn ? 0.5 * (1.0 - cos(.pi * Double(i) / fadeIn)) : 1.0
            let rem = Double(count - 1 - i) / tail
            let outEnv = rem >= 1.0 ? 1.0 : rem <= 0.0 ? 0.0 : 0.5 * (1.0 - cos(.pi * rem))
            let v = tanh(buf[i] * 0.92) * inEnv * outEnv
            buf[i] = v
            sum += v
        }
        let dc = sum / Double(count)
        var peak = 0.0
        for i in 0..<count {
            let v = (i == 0 || i == count - 1) ? 0.0 : buf[i] - dc
            buf[i] = v
            peak = max(peak, abs(v))
        }
        let scale = peak > 1e-6 ? targetPeak / peak : 0.0
        var out = [Float](repeating: 0, count: count)
        for i in 1..<(count - 1) {
            out[i] = Float(max(-0.92, min(0.92, buf[i] * scale)))
        }
        return out
    }
}

@MainActor
public final class LedgerEarconPlayer {
    public static let shared = LedgerEarconPlayer()
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let format = AVAudioFormat(standardFormatWithSampleRate: LedgerEarconSynth.sampleRate, channels: 1)!
    private var prepared = false
    private var cache: [String: AVAudioPCMBuffer] = [:]

    private init() {}

    private func ensureReady() -> Bool {
        if !prepared {
            do {
                try AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
                try AVAudioSession.sharedInstance().setActive(true)
            } catch {
                // Silent fallback if audio session unavailable
            }
            engine.attach(player)
            engine.connect(player, to: engine.mainMixerNode, format: format)
            prepared = true
        }
        if !engine.isRunning {
            do { try engine.start() } catch { return false }
        }
        return true
    }

    private func play(key: String, builder: () -> [Float]) {
        guard ensureReady() else { return }
        let buffer: AVAudioPCMBuffer
        if let existing = cache[key] {
            buffer = existing
        } else {
            let samples = builder()
            guard let pcm = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)) else { return }
            pcm.frameLength = AVAudioFrameCount(samples.count)
            if let ch = pcm.floatChannelData?[0] {
                samples.withUnsafeBufferPointer { ptr in
                    if let base = ptr.baseAddress {
                        ch.initialize(from: base, count: samples.count)
                    }
                }
            }
            cache[key] = pcm
            buffer = pcm
        }
        player.stop()
        player.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
        player.play()
    }

    public func playSelection(index: Int) {
        let idx = ((index % LedgerEarconSynth.keys.count) + LedgerEarconSynth.keys.count) % LedgerEarconSynth.keys.count
        play(key: "sel_\(idx)") { LedgerEarconSynth.selection(index: idx) }
    }

    public func playTypeSwitch(income: Bool) {
        play(key: income ? "sw_inc" : "sw_exp") { LedgerEarconSynth.typeSwitch(income: income) }
    }

    public func playCompletion() {
        play(key: "comp") { LedgerEarconSynth.completion() }
    }
}
