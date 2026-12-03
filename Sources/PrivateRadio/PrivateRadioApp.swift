import SwiftUI
import AppKit

// MARK: - 主界面
struct ContentView: View {
    @EnvironmentObject var engine: RadioEngine
    @State private var pickerStation: Int? = nil

    var body: some View {
        ZStack {
            // 粉色渐变背景
            LinearGradient(
                colors: [
                    Color(red: 1.0, green: 0.42, blue: 0.52),
                    Color(red: 0.94, green: 0.24, blue: 0.38),
                    Color(red: 0.82, green: 0.13, blue: 0.28),
                ],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 14) {
                // 顶部
                HStack(spacing: 12) {
                    if let img = NSImage(named: "AppIcon") {
                        Image(nsImage: img)
                            .resizable().frame(width: 48, height: 48)
                            .cornerRadius(10)
                            .shadow(radius: 4)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("私人电台").font(.system(size: 21, weight: .bold)).foregroundColor(.white)
                        Text("三台直播 · 原生解码 · 可换音源").font(.system(size: 11)).foregroundColor(.white.opacity(0.82))
                    }
                    Spacer()
                }
                .padding(.horizontal, 20)

                // 电台列表
                VStack(spacing: 9) {
                    ForEach(engine.stations) { station in
                        let idx = station.id
                        let selected = idx == engine.currentIndex
                        VStack(spacing: 0) {
                            HStack(spacing: 12) {
                                ZStack {
                                    Circle()
                                        .fill(selected ? Color.white : Color.white.opacity(0.18))
                                        .frame(width: 30, height: 30)
                                    Text("\(idx + 1)")
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundColor(selected ? Color(red: 0.86, green: 0.15, blue: 0.3) : .white)
                                }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(station.name)
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundColor(.white)
                                    Text(selected ? "音源\(engine.currentSourceIndex + 1) · \(engine.currentSource?.name ?? "")" : station.sub)
                                        .font(.system(size: 11))
                                        .foregroundColor(.white.opacity(0.78))
                                }
                                Spacer()
                                if selected && engine.isPlaying {
                                    Image(systemName: "waveform").foregroundColor(.white)
                                }
                            }
                            .contentShape(Rectangle())
                            .onTapGesture { engine.select(idx) }

                            // 换音源按钮（仅选中台显示）
                            if selected {
                                Button {
                                    pickerStation = idx
                                } label: {
                                    HStack(spacing: 4) {
                                        Image(systemName: "arrow.left.arrow.right")
                                        Text("换音源（\(station.sources.count)路）›")
                                    }
                                    .font(.system(size: 11))
                                    .foregroundColor(.white.opacity(0.9))
                                }
                                .buttonStyle(.plain)
                                .frame(maxWidth: .infinity, alignment: .trailing)
                                .padding(.top, 4)
                            }
                        }
                        .padding(12)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(selected ? Color.white.opacity(0.22) : Color.black.opacity(0.1))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(selected ? Color.white.opacity(0.7) : Color.white.opacity(0.15), lineWidth: selected ? 1.5 : 1)
                        )
                    }
                }
                .padding(.horizontal, 20)

                // 状态
                HStack(spacing: 8) {
                    if engine.isBuffering {
                        ProgressView().scaleEffect(0.7).frame(width: 14, height: 14)
                    } else if engine.isPlaying {
                        Circle().fill(Color.green).frame(width: 9, height: 9)
                    }
                    Text(engine.statusText)
                        .font(.system(size: 12)).foregroundColor(.white.opacity(0.95)).lineLimit(1)
                    Spacer()
                }
                .padding(.horizontal, 20)

                // 播放 & 音量
                HStack(spacing: 14) {
                    Button { engine.toggle() } label: {
                        ZStack {
                            Circle().fill(Color.white).frame(width: 52, height: 52)
                            Image(systemName: engine.isPlaying ? "pause.fill" : "play.fill")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundColor(Color(red: 0.86, green: 0.15, blue: 0.3))
                                .offset(x: engine.isPlaying ? 0 : 2)
                        }
                    }
                    .buttonStyle(.plain)
                    .help(engine.isPlaying ? "暂停" : "播放")

                    Image(systemName: "speaker.wave.2.fill").foregroundColor(.white.opacity(0.9))
                    Slider(value: $engine.volume, in: 0...1).accentColor(.white).frame(width: 150)
                    Text("\(Int(engine.volume * 100))")
                        .font(.system(size: 11).monospacedDigit())
                        .foregroundColor(.white.opacity(0.85)).frame(width: 24, alignment: .trailing)
                }
                .padding(.horizontal, 20)

                Divider().background(Color.white.opacity(0.25))

                // 开机自播
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("开机自动播放").font(.system(size: 13, weight: .medium)).foregroundColor(.white)
                        Text("登录后自动启动并播放上次电台").font(.system(size: 10)).foregroundColor(.white.opacity(0.75))
                    }
                    Spacer()
                    Toggle("", isOn: Binding(
                        get: { engine.launchAtLogin },
                        set: { engine.setLaunchAtLogin($0) }
                    ))
                    .toggleStyle(.switch).tint(.white).labelsHidden()
                }
                .padding(.horizontal, 20)

                Spacer(minLength: 4)

                Text("支持系统媒体键 · 音源选择按台记忆")
                    .font(.system(size: 10)).foregroundColor(.white.opacity(0.7))
            }
            .padding(.vertical, 18)
        }
        .frame(width: 420, height: 560)
        .sheet(isPresented: Binding(
            get: { pickerStation != nil },
            set: { if !$0 { pickerStation = nil } }
        )) {
            SourcePickerView(stationIdx: pickerStation ?? 0)
                .environmentObject(engine)
        }
        .onAppear {
            if UserDefaults.standard.bool(forKey: "autoplayOnLaunch") { engine.play() }
        }
    }
}

// MARK: - 音源选择弹窗
struct SourcePickerView: View {
    let stationIdx: Int
    @EnvironmentObject var engine: RadioEngine
    @Environment(\.dismiss) private var dismiss

    private var station: Station? {
        guard stationIdx >= 0 && stationIdx < engine.stations.count else { return nil }
        return engine.stations[stationIdx]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("选择音源").font(.system(size: 18, weight: .bold))
                    Text(station?.name ?? "").font(.system(size: 12)).foregroundColor(.secondary)
                }
                Spacer()
                Button("关闭") { dismiss() }
            }

            if let station = station {
                if station.sources.count == 1 {
                    Text("实测只有 1 条线路（其余网址都是同一条流）")
                        .font(.system(size: 12)).foregroundColor(.secondary)
                }

                ForEach(Array(station.sources.enumerated()), id: \.offset) { idx, source in
                    let isCurrent = (stationIdx == engine.currentIndex && idx == engine.currentSourceIndex)
                    Button {
                        if stationIdx != engine.currentIndex { engine.select(stationIdx) }
                        engine.selectSource(idx)
                        dismiss()
                    } label: {
                        HStack(spacing: 10) {
                            ZStack {
                                Circle()
                                    .fill(isCurrent ? Color(red: 0.86, green: 0.15, blue: 0.3) : Color.gray.opacity(0.2))
                                    .frame(width: 26, height: 26)
                                Text("\(idx + 1)")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(isCurrent ? .white : .primary)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text(source.name).font(.system(size: 14, weight: .medium))
                                Text(source.spec).font(.system(size: 11)).foregroundColor(.secondary)
                            }
                            Spacer()
                            if isCurrent {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundColor(Color(red: 0.86, green: 0.15, blue: 0.3))
                            }
                        }
                        .padding(10)
                        .background(RoundedRectangle(cornerRadius: 10).fill(isCurrent ? Color(red: 0.94, green: 0.24, blue: 0.38).opacity(0.1) : Color.gray.opacity(0.06)))
                    }
                    .buttonStyle(.plain)
                }

                Text("选中的线路会记住，下次打开这个台默认用它")
                    .font(.system(size: 11)).foregroundColor(.secondary)
                    .padding(.top, 4)
            }

            Spacer(minLength: 0)
        }
        .padding(20)
        .frame(width: 420, height: 380)
    }
}

// MARK: - App 入口
@main
struct PrivateRadioApp: App {
    @StateObject private var engine = RadioEngine()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(engine)
                .frame(width: 420, height: 560)
        }
        .windowStyle(.titleBar)
        .windowToolbarStyle(.unified)
    }
}
