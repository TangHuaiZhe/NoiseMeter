import AVFoundation
import Combine
import Foundation

struct Reading: Identifiable {
    let id = UUID()
    let time: Double
    let level: Double
}

// The audio callback only updates numerical statistics. No audio is stored.
private final class AudioStatistics: @unchecked Sendable {
    private let lock = NSLock()
    private var energy = 0.0
    private var samples = 0.0
    private var weightedPower = 0.0
    private var maximumPower = 0.0
    private var timeConstant = 0.125

    func setSlow(_ slow: Bool) {
        lock.lock()
        timeConstant = slow ? 1 : 0.125
        lock.unlock()
    }

    func consume(_ buffer: AVAudioPCMBuffer) {
        guard let channels = buffer.floatChannelData, buffer.frameLength > 0 else { return }
        // Use one microphone channel to avoid phase cancellation from averaging channels.
        let count = Int(buffer.frameLength)
        var sum = 0.0
        for index in 0..<count {
            let sample = Double(channels[0][index])
            sum += sample * sample
        }
        let power = sum / Double(count)
        lock.lock()
        weightedPower = NoiseMath.smoothedPower(previous: weightedPower, next: power,
                                               duration: Double(count) / buffer.format.sampleRate,
                                               timeConstant: timeConstant)
        maximumPower = max(maximumPower, weightedPower)
        energy += sum
        samples += Double(count)
        lock.unlock()
    }

    func snapshot() -> (current: Double, average: Double, maximum: Double, hasSamples: Bool) {
        lock.lock()
        defer { lock.unlock() }
        return (weightedPower, energy / max(samples, 1), maximumPower, samples > 0)
    }

    func reset() {
        lock.lock()
        energy = 0
        samples = 0
        weightedPower = 0
        maximumPower = 0
        lock.unlock()
    }
}

@MainActor
final class SoundMeter: ObservableObject {
    @Published private(set) var isRunning = false
    @Published private(set) var isStarting = false
    @Published private(set) var level = 0.0
    @Published private(set) var average = 0.0
    @Published private(set) var maximum = 0.0
    @Published private(set) var elapsed = 0.0
    @Published private(set) var hasReading = false
    @Published private(set) var readings: [Reading] = []
    @Published var errorMessage: String?
    @Published var slow = false {
        didSet { statistics.setSlow(slow) }
    }
    @Published var calibration = UserDefaults.standard.object(forKey: "calibration") as? Double ?? 100 {
        didSet {
            UserDefaults.standard.set(calibration, forKey: "calibration")
            reset()
        }
    }

    private let statistics = AudioStatistics()
    private var engine: AVAudioEngine?
    private var timer: Timer?
    private var generation = 0
    private var lastTick: Date?

    func start() async {
        guard !isRunning, !isStarting else { return }
        isStarting = true
        generation += 1
        let requestGeneration = generation
        let granted = await AVAudioApplication.requestRecordPermission()
        guard requestGeneration == generation else { return }
        defer { isStarting = false }
        guard granted else {
            errorMessage = "需要麦克风权限才能测量。请在“设置 → 分贝仪 → 麦克风”中开启权限。"
            return
        }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: [])
            try session.setActive(true)
            if let builtIn = session.availableInputs?.first(where: { $0.portType == .builtInMic }) {
                try session.setPreferredInput(builtIn)
            }
            let audioEngine = AVAudioEngine()
            let input = audioEngine.inputNode
            let format = input.outputFormat(forBus: 0)
            guard format.sampleRate > 0, format.channelCount > 0 else {
                throw NSError(domain: "SoundMeter", code: 1,
                              userInfo: [NSLocalizedDescriptionKey: "麦克风当前不可用，请断开外接音频设备后重试。"])
            }
            let stats = statistics
            input.installTap(onBus: 0, bufferSize: 2048, format: format) { buffer, _ in
                stats.consume(buffer)
            }
            engine = audioEngine
            audioEngine.prepare()
            try audioEngine.start()
            isRunning = true
            lastTick = Date()
            timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
                Task { @MainActor in self?.update() }
            }
        } catch {
            stop()
            errorMessage = "无法开始测量：\(error.localizedDescription)"
        }
    }

    func stop() {
        generation += 1
        isStarting = false
        timer?.invalidate()
        timer = nil
        if let engine {
            engine.stop()
            engine.inputNode.removeTap(onBus: 0)
        }
        engine = nil
        isRunning = false
        lastTick = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    func reset() {
        statistics.reset()
        level = 0
        average = 0
        maximum = 0
        elapsed = 0
        hasReading = false
        readings.removeAll()
        lastTick = isRunning ? Date() : nil
    }

    private func update() {
        guard isRunning else { return }
        let now = Date()
        elapsed += now.timeIntervalSince(lastTick ?? now)
        lastTick = now
        let values = statistics.snapshot()
        guard values.hasSamples else { return }
        hasReading = true
        level = NoiseMath.decibels(power: values.current, offset: calibration)
        average = NoiseMath.decibels(power: values.average, offset: calibration)
        maximum = NoiseMath.decibels(power: values.maximum, offset: calibration)
        readings.append(Reading(time: elapsed, level: level))
        readings.removeAll { $0.time < elapsed - 60 }
    }
}
