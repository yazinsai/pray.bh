import AppKit

/// A soft two-note bell, synthesised so the app ships no audio files.
enum Chime {
    private static var sound: NSSound?

    static func play() {
        if sound == nil, let data = makeWAV() { sound = NSSound(data: data) }
        sound?.stop()
        sound?.volume = 0.6
        sound?.play()
    }

    private static func makeWAV() -> Data? {
        let rate = 44_100.0
        let duration = 3.2
        let count = Int(rate * duration)
        var samples = [Double](repeating: 0, count: count)

        // Inharmonic partials give a struck-bell timbre rather than a beep.
        let partials: [(ratio: Double, amp: Double, decay: Double)] = [
            (1.0, 1.0, 1.25), (2.0, 0.42, 0.75), (2.76, 0.22, 0.5), (5.4, 0.07, 0.22), (0.5, 0.12, 1.6),
        ]
        // E5 then the A5 above it, a rising fourth: an invitation, not an alarm.
        let strikes: [(start: Double, freq: Double, gain: Double)] = [(0, 659.25, 0.8), (0.34, 880.0, 0.65)]
        for strike in strikes {
            let offset = Int(strike.start * rate)
            for i in 0..<(count - offset) {
                let t = Double(i) / rate
                let attack = min(1, t / 0.004)
                var v = 0.0
                for p in partials {
                    v += p.amp * exp(-t / p.decay) * sin(2 * .pi * strike.freq * p.ratio * t)
                }
                samples[offset + i] += v * attack * strike.gain
            }
        }
        let peak = samples.map(abs).max() ?? 1
        let pcm = samples.map { Int16(max(-1, min(1, $0 / peak * 0.5)) * Double(Int16.max)) }

        var data = Data()
        func append<T: FixedWidthInteger>(_ v: T) { withUnsafeBytes(of: v.littleEndian) { data.append(contentsOf: $0) } }
        data.append(contentsOf: Array("RIFF".utf8)); append(UInt32(36 + pcm.count * 2))
        data.append(contentsOf: Array("WAVEfmt ".utf8)); append(UInt32(16)); append(UInt16(1)); append(UInt16(1))
        append(UInt32(rate)); append(UInt32(rate * 2)); append(UInt16(2)); append(UInt16(16))
        data.append(contentsOf: Array("data".utf8)); append(UInt32(pcm.count * 2))
        pcm.forEach { append($0) }
        return data
    }
}
