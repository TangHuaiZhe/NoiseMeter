import Foundation

enum NoiseMath {
    // dBFS is a digital signal level, not an absolute sound-pressure level.
    // A reference sound-level meter is required to determine this offset.
    static func decibels(power: Double, offset: Double) -> Double {
        10 * log10(max(power, 1e-12)) + offset
    }

    static func smoothedPower(previous: Double, next: Double, duration: Double, timeConstant: Double) -> Double {
        let weight = exp(-duration / timeConstant)
        return previous * weight + next * (1 - weight)
    }
}
