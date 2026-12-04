import Foundation
import AVFoundation
import MediaPlayer
import Combine
import ServiceManagement
import SwiftUI
import AppKit

// MARK: - 音源（车机 3.4 实测清单，2026-12-03）
struct Source: Identifiable, Equatable {
    let id = UUID()
    let name: String
    let url: String
    let spec: String
}

struct Station: Identifiable, Equatable {
    let id: Int
    let name: String
    let sub: String
    let sources: [Source]

    static let all: [Station] = [
        Station(id: 0, name: "清晨音乐台", sub: "晨间轻音乐", sources: [
            Source(name: "蜻蜓 MP3 直推", url: "https://lhttp.qingting.fm/live/4915/64k.mp3", spec: "★默认 · MP3 64k / 48kHz · 无 SBR"),
            Source(name: "蜻蜓 HLS", url: "https://ls.qingting.fm/live/4915.m3u8", spec: "原线路 · HE-AAC 65k → 48kHz"),
            Source(name: "喜马拉雅 AAC", url: "https://live.xmcdn.com/live/1011/64.m3u8", spec: "另一路 · HE-AAC 65k → 44.1kHz"),
            Source(name: "喜马拉雅 TS", url: "https://live.ximalaya.com/radio-first-page-app/live/1011/64.m3u8?transcode=ts", spec: "封装不同 · HE-AAC 65k → 44.1kHz"),
            Source(name: "蜻蜓 HLS (TS)", url: "https://ls.qingting.fm/live/4915/64k.m3u8", spec: "另一种分片 · HE-AAC 69k → 48kHz"),
        ]),
        Station(id: 1, name: "891 线上音乐台", sub: "华语流行", sources: [
            Source(name: "fm891 主线路", url: "https://live.fm891.net/192k.aac", spec: "唯一线路 · AAC-LC 132k / 48kHz"),
        ]),
        Station(id: 2, name: "FM99.9 犀牛音乐", sub: "石家庄鹿泉", sources: [
            Source(name: "喜马拉雅 AAC", url: "https://live.xmcdn.com/live/2572/64.m3u8", spec: "原线路 · HE-AAC 65k → 44.1kHz"),
            Source(name: "喜马拉雅 TS", url: "https://live.ximalaya.com/radio-first-page-app/live/2572/64.m3u8?transcode=ts", spec: "封装不同 · HE-AAC 74k → 44.1kHz"),
        ]),
    ]
}

// MARK: - 播放引擎
@MainActor
final class RadioEngine: ObservableObject {
    @Published var stations: [Station] = Station.all
    @Published var currentIndex: Int = UserDefaults.standard.integer(forKey: "stationIndex") {
        didSet { UserDefaults.standard.set(currentIndex, forKey: "stationIndex") }
    }
    @Published var sourceIndices: [Int] = {
        let n = Station.all.count
        return (0..<n).map { UserDefaults.standard.integer(forKey: "source_index_\($0)") }
    }()
    @Published var isPlaying = false
    @Published var isBuffering = false
    @Published var statusText = "准备就绪"
    @Published var volume: Double = UserDefaults.standard.object(forKey: "volume") as? Double ?? 0.85 {
        didSet {
            UserDefaults.standard.set(volume, forKey: "volume")
            player?.volume = Float(volume)
        }
    }
    @Published var launchAtLogin = false

    private var player: AVPlayer?
    private var statusObserver: NSKeyValueObservation?
    private var timeControlObserver: NSKeyValueObservation?
    private var retryWork: DispatchWorkItem?
    private var stallWork: DispatchWorkItem?
    private var retryCount = 0
    private var wakeObserver: NSObjectProtocol?

    var current: Station {
        let i = min(max(currentIndex, 0), stations.count - 1)
        return stations[i]
    }

    var currentSourceIndex: Int {
        let i = min(max(currentIndex, 0), sourceIndices.count - 1)
        let maxIdx = current.sources.count - 1
        return min(max(sourceIndices[i], 0), max(0, maxIdx))
    }

    var currentSource: Source? {
        let sources = current.sources
        return sources.isEmpty ? nil : sources[currentSourceIndex]
    }

    init() {
        if currentIndex < 0 || currentIndex >= stations.count { currentIndex = 0 }
        // v1.2 一次性迁移：清晨台默认源改为 MP3 直推(索引0)，避免老偏好仍指向 HLS
        if !UserDefaults.standard.bool(forKey: "src_migrated_350") {
            sourceIndices[0] = 0
            UserDefaults.standard.set(true, forKey: "src_migrated_350")
        }
        for i in 0..<sourceIndices.count {
            let maxIdx = stations[i].sources.count - 1
            if sourceIndices[i] < 0 || sourceIndices[i] > maxIdx { sourceIndices[i] = 0 }
        }
        setupRemoteCommands()
        setupWakeObserver()
        refreshLaunchStatus()
    }

    deinit {
        retryWork?.cancel()
        stallWork?.cancel()
        if let o = wakeObserver { NotificationCenter.default.removeObserver(o) }
    }

    // MARK: - 播放控制
    func toggle() { isPlaying ? pause() : play() }

    func play() { connect() }

    func pause() {
        cancelRetry()
        player?.pause()
        isPlaying = false
        isBuffering = false
        statusText = "已暂停"
        updateNowPlaying(rate: 0)
    }

    func select(_ index: Int) {
        guard index != currentIndex else { return }
        currentIndex = index
        if isPlaying { connect() } else {
            statusText = "已选择 \(current.name) · 音源\(currentSourceIndex + 1)"
        }
    }

    /// 切换音源（按台记忆）
    func selectSource(_ index: Int) {
        guard index != currentSourceIndex else { return }
        sourceIndices[currentIndex] = index
        UserDefaults.standard.set(index, forKey: "source_index_\(currentIndex)")
        statusText = "已切换音源\(index + 1)，正在连接…"
        if isPlaying { connect() }
    }

    private func connect() {
        cancelRetry()
        teardownPlayer()

        guard let source = currentSource, let url = URL(string: source.url) else {
            statusText = "地址无效"
            return
        }

        let item = AVPlayerItem(url: url)
        let p = AVPlayer(playerItem: item)
        p.volume = Float(volume)
        p.automaticallyWaitsToMinimizeStalling = true
        player = p

        observe(player: p, item: item)
        p.play()
        isPlaying = true
        isBuffering = true
        statusText = "连接中… \(current.name) 音源\(currentSourceIndex + 1)"
        updateNowPlaying(rate: 1)
    }

    private func teardownPlayer() {
        statusObserver?.invalidate(); statusObserver = nil
        timeControlObserver?.invalidate(); timeControlObserver = nil
        player?.pause()
        player = nil
    }

    private func observe(player p: AVPlayer, item: AVPlayerItem) {
        statusObserver = item.observe(\.status, options: [.initial, .new]) { [weak self] item, _ in
            Task { @MainActor in
                guard let self, self.player === p else { return }
                switch item.status {
                case .readyToPlay:
                    self.retryCount = 0
                    self.isBuffering = false
                    self.statusText = "正在播放 · 音源\(self.currentSourceIndex + 1) \(self.currentSource?.name ?? "")"
                    self.updateNowPlaying(rate: 1)
                case .failed:
                    self.isBuffering = false
                    self.statusText = "连接失败，重试中…"
                    self.scheduleRetry()
                default:
                    break
                }
            }
        }

        timeControlObserver = p.observe(\.timeControlStatus, options: [.initial, .new]) { [weak self] p, _ in
            Task { @MainActor in
                guard let self, self.player === p else { return }
                switch p.timeControlStatus {
                case .playing:
                    self.isBuffering = false
                    self.isPlaying = true
                    self.statusText = "正在播放 · 音源\(self.currentSourceIndex + 1) \(self.currentSource?.name ?? "")"
                    self.updateNowPlaying(rate: 1)
                case .waitingToPlayAtSpecifiedRate:
                    self.isBuffering = true
                    self.statusText = "缓冲中…"
                    self.scheduleStallCheck()
                case .paused:
                    self.isBuffering = false
                @unknown default:
                    break
                }
            }
        }
    }

    // MARK: - 重试：指数退避，最多 5 次
    private func scheduleRetry() {
        retryWork?.cancel()
        guard retryCount < 5 else {
            statusText = "连不上，点播放键重试"
            return
        }
        retryCount += 1
        let delay = Double(min(2 * retryCount, 10))
        statusText = "重连中（\(retryCount)/5）…"
        let work = DispatchWorkItem { [weak self] in
            Task { @MainActor in
                guard let self, self.isPlaying else { return }
                self.connect()
            }
        }
        retryWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    private func scheduleStallCheck() {
        stallWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            Task { @MainActor in
                guard let self, self.isPlaying, self.isBuffering else { return }
                self.statusText = "卡住了，重连中…"
                self.connect()
            }
        }
        stallWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 12, execute: work)
    }

    private func cancelRetry() {
        retryWork?.cancel(); retryWork = nil
        stallWork?.cancel(); stallWork = nil
    }

    // MARK: - 系统媒体键 / 锁屏信息
    private func setupRemoteCommands() {
        let cc = MPRemoteCommandCenter.shared()
        cc.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.play() }
            return .success
        }
        cc.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.pause() }
            return .success
        }
        cc.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.toggle() }
            return .success
        }
        cc.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.select(((self?.currentIndex ?? 0) + 1) % Station.all.count) }
            return .success
        }
        cc.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.select(((self?.currentIndex ?? 0) - 1 + Station.all.count) % Station.all.count) }
            return .success
        }
    }

    private func updateNowPlaying(rate: Double) {
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: current.name,
            MPMediaItemPropertyArtist: "私人电台",
            MPMediaItemPropertyAlbumTitle: currentSource?.spec ?? "",
            MPNowPlayingInfoPropertyPlaybackRate: NSNumber(value: rate),
            MPNowPlayingInfoPropertyDefaultPlaybackRate: NSNumber(value: 1.0),
        ]
        if let art = NSImage(named: "AppIcon") {
            info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: art.size) { _ in art }
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    // MARK: - 睡眠唤醒后自动重连
    private func setupWakeObserver() {
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.isPlaying else { return }
                self.connect()
            }
        }
    }

    // MARK: - 开机自播
    func refreshLaunchStatus() {
        if #available(macOS 13.0, *) {
            launchAtLogin = (SMAppService.mainApp.status == .enabled)
        } else {
            launchAtLogin = false
        }
    }

    func setLaunchAtLogin(_ on: Bool) {
        guard #available(macOS 13.0, *) else {
            statusText = "需要 macOS 13 或更新"
            return
        }
        do {
            if on { try SMAppService.mainApp.register() }
            else { try SMAppService.mainApp.unregister() }
            launchAtLogin = on
            UserDefaults.standard.set(on, forKey: "autoplayOnLaunch")
            statusText = on ? "已开启开机自播" : "已关闭开机自播"
        } catch {
            statusText = "开机自播设置失败：\(error.localizedDescription)"
            refreshLaunchStatus()
        }
    }
}
