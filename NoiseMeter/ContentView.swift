import AVFoundation
import Charts
import SwiftUI

struct ContentView: View {
    @StateObject private var meter = SoundMeter()
    @Environment(\.scenePhase) private var scenePhase
    @State private var showingCalibration = false
    private let accent = Color(red: 0.35, green: 0.94, blue: 0.78)

    private var levelColor: Color {
        meter.level >= 85 ? .orange : accent
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                header
                gauge
                statistics
                history
                information
            }
            .padding(24)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .background(Color(red: 0.035, green: 0.055, blue: 0.075).ignoresSafeArea())
        .safeAreaInset(edge: .bottom) {
            controls.padding(.horizontal, 24).padding(.vertical, 12)
                .frame(maxWidth: 560).frame(maxWidth: .infinity)
                .background(Color(red: 0.035, green: 0.055, blue: 0.075))
        }
        .sheet(isPresented: $showingCalibration) { calibrationSheet }
        .alert("测量提示", isPresented: Binding(get: { meter.errorMessage != nil }, set: { if !$0 { meter.errorMessage = nil } })) {
            Button("好", role: .cancel) { meter.errorMessage = nil }
            if AVAudioApplication.shared.recordPermission == .denied {
                Button("打开设置") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                }
            }
        } message: { Text(meter.errorMessage ?? "") }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { meter.stop() }
        }
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)) { _ in meter.stop() }
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.routeChangeNotification)) { notification in
            if let reason = notification.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt,
               reason == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue ||
               reason == AVAudioSession.RouteChangeReason.newDeviceAvailable.rawValue { meter.stop() }
        }
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.mediaServicesWereResetNotification)) { _ in meter.stop() }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 6) {
                Text("SOUND LEVEL").font(.caption.weight(.semibold)).tracking(3).foregroundStyle(accent)
                Text("分贝仪").font(.largeTitle.bold())
            }
            Spacer()
            Button { showingCalibration = true } label: {
                Image(systemName: "slider.horizontal.3").font(.title3).padding(14)
                    .background(.white.opacity(0.07), in: Circle())
            }
            .tint(.white)
            .accessibilityLabel("校准与测量说明")
        }
    }

    private var gauge: some View {
        VStack(spacing: 12) {
            HStack(spacing: 7) {
                Circle().fill(meter.isRunning ? accent : .gray).frame(width: 7, height: 7)
                Text(meter.isRunning ? "正在测量 · 内置麦克风" : "测量已暂停")
                    .font(.caption).foregroundStyle(.secondary)
            }
            ZStack {
                Circle().trim(from: 0.12, to: 0.88).stroke(.white.opacity(0.07), style: StrokeStyle(lineWidth: 16, lineCap: .round))
                    .rotationEffect(.degrees(90))
                Circle().trim(from: 0.12, to: 0.12 + 0.76 * min(max(meter.level / 120, 0), 1))
                    .stroke(levelColor.gradient, style: StrokeStyle(lineWidth: 16, lineCap: .round))
                    .rotationEffect(.degrees(90)).animation(.easeOut(duration: 0.15), value: meter.level)
                VStack(spacing: 6) {
                    Text(meter.hasReading ? String(format: "%.1f", meter.level) : "—")
                        .font(.system(size: 70, weight: .light, design: .rounded)).monospacedDigit()
                        .contentTransition(.numericText())
                    Text("dB · 估算声级").font(.subheadline).foregroundStyle(.secondary)
                    Text(meter.hasReading ? noiseDescription : "点击开始，感知周围的声音")
                        .font(.subheadline.weight(.medium)).foregroundStyle(levelColor).padding(.top, 8)
                }
            }
            .frame(width: 280, height: 280)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("当前估算声级")
            .accessibilityValue(meter.hasReading ? String(format: "%.1f 分贝", meter.level) : "尚未测量")
            Text("未加权 · \(meter.slow ? "SLOW 1 秒" : "FAST 125 毫秒")")
                .font(.caption.monospaced()).foregroundStyle(.secondary)
        }
        .padding(.vertical, 12)
    }

    private var noiseDescription: String {
        switch meter.level {
        case ..<35: return "安静 · 轻声环境"
        case ..<55: return "舒适 · 日常室内"
        case ..<70: return "较响 · 交谈或街道"
        case ..<85: return "嘈杂 · 建议减少暴露"
        default: return "很响 · 注意听力保护"
        }
    }

    private var statistics: some View {
        HStack(spacing: 0) {
            stat("平均 Leq", value: meter.average)
            Rectangle().fill(.white.opacity(0.1)).frame(width: 1, height: 38)
            stat("最大声级", value: meter.maximum)
            Rectangle().fill(.white.opacity(0.1)).frame(width: 1, height: 38)
            VStack(spacing: 8) {
                Text("测量时长").font(.caption).foregroundStyle(.secondary)
                Text(String(format: "%02d:%02d", Int(meter.elapsed) / 60, Int(meter.elapsed) % 60))
                    .font(.title3.weight(.semibold).monospacedDigit())
            }.frame(maxWidth: .infinity)
        }
        .padding(.vertical, 20)
        .background(.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 22))
    }

    private func stat(_ title: String, value: Double) -> some View {
        VStack(spacing: 8) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(meter.hasReading ? String(format: "%.1f", value) : "—")
                .font(.title3.weight(.semibold).monospacedDigit())
        }.frame(maxWidth: .infinity)
    }

    private var history: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text("噪声趋势").font(.headline)
                Spacer()
                Text("最近 60 秒").font(.caption).foregroundStyle(.secondary)
            }
            Chart(meter.readings) { reading in
                AreaMark(x: .value("时间", reading.time), yStart: .value("基线", 0), yEnd: .value("声级", reading.level))
                    .foregroundStyle(LinearGradient(colors: [accent.opacity(0.25), accent.opacity(0.01)], startPoint: .top, endPoint: .bottom))
                LineMark(x: .value("时间", reading.time), y: .value("声级", reading.level))
                    .foregroundStyle(accent).lineStyle(StrokeStyle(lineWidth: 2))
            }
            .chartXScale(domain: max(0, meter.elapsed - 60)...max(60, meter.elapsed))
            .chartYScale(domain: min(0, (meter.readings.map(\.level).min() ?? 0).rounded(.down))...max(120, (meter.readings.map(\.level).max() ?? 120).rounded(.up)))
            .chartXAxis(.hidden)
            .chartYAxis { AxisMarks(position: .leading, values: [0, 40, 80, 120]) }
            .frame(height: 150)
            .accessibilityLabel("最近一分钟的估算噪声曲线")
        }
        .padding(20)
        .background(.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 22))
    }

    private var controls: some View {
        VStack(spacing: 16) {
            HStack(spacing: 12) {
                Button {
                    if meter.isRunning { meter.stop() } else { Task { await meter.start() } }
                } label: {
                    Label(meter.isStarting ? "准备中…" : meter.isRunning ? "暂停测量" : "开始测量",
                          systemImage: meter.isRunning ? "pause.fill" : "waveform")
                        .font(.headline).frame(maxWidth: .infinity).padding(.vertical, 18)
                }
                .background(accent, in: RoundedRectangle(cornerRadius: 18)).foregroundStyle(.black)
                .disabled(meter.isStarting)
                Button { meter.reset() } label: {
                    Image(systemName: "arrow.counterclockwise").font(.title3).frame(width: 58, height: 58)
                }
                .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 18)).tint(.white)
                .accessibilityLabel("清空读数并重新计时")
            }
            Toggle("慢速响应（SLOW）", isOn: $meter.slow).font(.subheadline).tint(accent)
                .disabled(meter.isRunning || meter.isStarting)
        }
    }

    private var information: some View {
        Label("参考测量，不是专业声级计。未校准的读数可能存在较大误差；不适用于职业安全或法律取证。", systemImage: "info.circle")
            .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
    }

    private var calibrationSheet: some View {
        NavigationStack {
            Form {
                Section {
                    Text(String(format: "%+.1f dB", meter.calibration)).font(.title.monospacedDigit())
                    Slider(value: $meter.calibration, in: 60...140, step: 0.5)
                    Stepper("微调 0.5 dB", value: $meter.calibration, in: 60...140, step: 0.5)
                    Button("恢复默认值（+100 dB）") { meter.calibration = 100 }
                } header: {
                    Text("校准偏移")
                } footer: {
                    Text("估算值 = 麦克风数字信号 dBFS + 偏移量。默认 +100 dB 仅是初始假设，并非出厂校准。修改校准值会清空本轮数据。")
                }
                Section("如何校准") {
                    Text("将 iPhone 与可靠的参考声级计放在同一位置，在稳定噪声下调整偏移，使两者读数接近。请勿遮挡麦克风，断开蓝牙或外接麦克风。不同频率和音量下仍可能有误差。")
                }
                Section("测量与隐私") {
                    Text("使用未加权 RMS 信号与 FAST / SLOW 时间响应，不是 dB(A)。平均 Leq 按信号能量计算，最大值是本轮最高时间加权声级，不是瞬时声压峰值。")
                    Text("音频仅在内存中实时分析，不录音、不上传。切换到后台或接听电话时自动暂停；返回后请手动继续。")
                }
            }
            .navigationTitle("校准与说明").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { showingCalibration = false } } }
        }
    }
}
