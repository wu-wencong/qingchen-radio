import SwiftUI
import AppKit

// MARK: - 主界面
struct ContentView: View {
    @EnvironmentObject var engine: RadioEngine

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

            VStack(spacing: 16) {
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
                        Text("三台直播 · 原生解码 · 音质同 iPhone").font(.system(size: 11)).foregroundColor(.white.opacity(0.82))
                    }
                    Spacer()
                }
                .padding(.horizontal, 20)

                // 电台列表
                VStack(spacing: 10) {
                    ForEach(engine.stations) { station in
                        let idx = station.id
                        let selected = idx == engine.currentIndex
                        Button {
                            engine.select(idx)
                        } label: {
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
                                    Text(station.spec)
                                        .font(.system(size: 11))
                                        .foregroundColor(.white.opacity(0.78))
                                }
                                Spacer()
                                if selected && engine.isPlaying {
                                    Image(systemName: "waveform")
                                        .foregroundColor(.white)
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
                        .buttonStyle(.plain)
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
                        .font(.system(size: 12))
                        .foregroundColor(.white.opacity(0.95))
                        .lineLimit(1)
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

                    Image(systemName: "speaker.wave.2.fill")
                        .foregroundColor(.white.opacity(0.9))
                    Slider(value: $engine.volume, in: 0...1)
                        .accentColor(.white)
                        .frame(width: 150)
                    Text("\(Int(engine.volume * 100))")
                        .font(.system(size: 11).monospacedDigit())
                        .foregroundColor(.white.opacity(0.85))
                        .frame(width: 24, alignment: .trailing)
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
                    .toggleStyle(.switch)
                    .tint(.white)
                    .labelsHidden()
                }
                .padding(.horizontal, 20)

                Spacer(minLength: 4)

                Text("支持系统媒体键（播放/暂停/上一台/下一台）")
                    .font(.system(size: 10))
                    .foregroundColor(.white.opacity(0.7))
            }
            .padding(.vertical, 20)
        }
        .frame(width: 420, height: 520)
        .onAppear {
            if UserDefaults.standard.bool(forKey: "autoplayOnLaunch") { engine.play() }
        }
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
                .frame(width: 420, height: 520)
        }
        .windowStyle(.titleBar)
        .windowToolbarStyle(.unified)
    }
}
