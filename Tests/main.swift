import Foundation

func expectClose(_ actual: Double, _ expected: Double, _ name: String) {
    precondition(abs(actual - expected) < 1e-8, "\(name): \(actual) != \(expected)")
}

expectClose(NoiseMath.decibels(power: 1, offset: 100), 100, "Full-scale reference")
expectClose(NoiseMath.decibels(power: 0.01, offset: 100), 80, "RMS conversion")
expectClose(NoiseMath.decibels(power: 0, offset: 100), -20, "Silence is finite")
expectClose(NoiseMath.decibels(power: 0.01, offset: 104.5), 84.5, "Calibration")
expectClose(NoiseMath.smoothedPower(previous: 0, next: 1, duration: 0.125, timeConstant: 0.125), 1 - exp(-1), "FAST time weighting")
expectClose(NoiseMath.smoothedPower(previous: 0, next: 1, duration: 1, timeConstant: 1), 1 - exp(-1), "SLOW time weighting")
expectClose(NoiseMath.smoothedPower(previous: 0.25, next: 0.25, duration: 0.1, timeConstant: 1), 0.25, "Stable signal")
expectClose(NoiseMath.decibels(power: (0.01 + 1) / 2, offset: 0), 10 * log10(0.505), "Energy average, not arithmetic dB average")
print("PASS: 8 signal-math checks")
