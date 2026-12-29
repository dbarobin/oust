// Synthesizes the sound of an app going out: a crisp snap, a quick rush of air and a small, bright chime.
//   swift scripts/make-sound.swift
import Foundation

let rate = 44_100.0, length = Int(rate * 0.62)
var seed: UInt64 = 0x0057
func noise() -> Double {
    seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
    return Double(seed >> 33) / Double(1 << 30) - 1
}

var low = 0.0, band = 0.0
var samples = (0..<length).map { index -> Double in
    let t = Double(index) / rate
    // Snap: a few milliseconds of noise with a falling knock below it
    let snap = noise() * exp(-t * 420) * 0.55 + sin(2 * .pi * (190 * t + 5.2 * (1 - exp(-t * 60)))) * exp(-t * 48) * 0.5
    // Air: noise through a band-pass that sweeps upward
    let sweep = 700 + 5200 * min(t / 0.24, 1), f = 2 * sin(.pi * sweep / rate)
    let high = noise() - low - 0.55 * band
    band += f * high
    low += f * band
    let air = band * pow(sin(.pi * min(t / 0.26, 1)), 2) * 0.13
    // Chime: a fifth that starts when the air is out
    let s = t - 0.13
    let chime = s < 0 ? 0 : (sin(2 * .pi * 1318.5 * s) * exp(-s * 13) + sin(2 * .pi * 1975.5 * s) * exp(-s * 17) * 0.55 + sin(2 * .pi * 3951 * s) * exp(-s * 34) * 0.12) * 0.17 * min(s / 0.003, 1)
    return snap + air + chime
}
let peak = samples.map(abs).max()!
samples = samples.enumerated().map { $1 / peak * 0.5 * min(1, Double(length - $0) / (rate * 0.05)) }

var data = Data()
func add<T: FixedWidthInteger>(_ value: T) { withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) } }
data.append(contentsOf: "RIFF".utf8); add(UInt32(36 + length * 2)); data.append(contentsOf: "WAVEfmt ".utf8)
add(UInt32(16)); add(UInt16(1)); add(UInt16(1)); add(UInt32(rate)); add(UInt32(rate) * 2); add(UInt16(2)); add(UInt16(16))
data.append(contentsOf: "data".utf8); add(UInt32(length * 2))
samples.forEach { add(Int16($0 * 32767)) }
try data.write(to: URL(filePath: "Oust/Resources/oust.wav"))
print("Wrote \(data.count) bytes")
