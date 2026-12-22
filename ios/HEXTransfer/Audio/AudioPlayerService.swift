import AVFoundation
import Combine
import Foundation
import MediaPlayer

@MainActor
public final class AudioPlayerService: NSObject, ObservableObject {
    @Published public private(set) var currentTrack: AudioTrack?
    @Published public private(set) var isPlaying = false
    @Published public private(set) var currentTime: TimeInterval = 0
    @Published public private(set) var duration: TimeInterval = 0
    @Published public var repeatMode: AudioRepeatMode = .off
    @Published public var isShuffleEnabled = false

    private let player = AVPlayer()
    private var timeObserver: Any?
    private var queue: [AudioTrack] = []
    private var queueIndex = 0
    private var endObserver: NSObjectProtocol?
    private var interruptionObserver: NSObjectProtocol?
    private var routeObserver: NSObjectProtocol?
    private weak var libraryStore: AudioLibraryStore?

    public var onPositionChanged: ((UUID, TimeInterval) -> Void)?

    public override init() {
        super.init()
        configureAudioSession()
        configureRemoteCommands()
        observeAudioSession()
    }

    deinit {
        if let timeObserver { player.removeTimeObserver(timeObserver) }
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
        if let interruptionObserver { NotificationCenter.default.removeObserver(interruptionObserver) }
        if let routeObserver { NotificationCenter.default.removeObserver(routeObserver) }
        MPRemoteCommandCenter.shared().playCommand.removeTarget(nil)
        MPRemoteCommandCenter.shared().pauseCommand.removeTarget(nil)
        MPRemoteCommandCenter.shared().nextTrackCommand.removeTarget(nil)
        MPRemoteCommandCenter.shared().previousTrackCommand.removeTarget(nil)
        MPRemoteCommandCenter.shared().changePlaybackPositionCommand.removeTarget(nil)
    }

    public func play(_ track: AudioTrack, queue: [AudioTrack], library: AudioLibraryStore) {
        libraryStore = library
        self.queue = queue
        self.queueIndex = queue.firstIndex(of: track) ?? 0
        currentTrack = track
        let url = library.fileURL(for: track)
        let item = AVPlayerItem(url: url)
        player.replaceCurrentItem(with: item)
        duration = track.duration ?? 0
        currentTime = min(track.lastPosition, max(0, duration - 0.25))
        if currentTime > 0 { player.seek(to: CMTime(seconds: currentTime, preferredTimescale: 600)) }
        installObservers(for: item)
        updateNowPlayingInfo()
        player.play()
        isPlaying = true
    }

    public func togglePlayPause() {
        if isPlaying { pause() } else { resume() }
    }

    public func pause() {
        player.pause()
        isPlaying = false
        persistCurrentPosition()
        updateNowPlayingInfo()
    }

    public func resume() {
        guard currentTrack != nil else { return }
        configureAudioSession()
        player.play()
        isPlaying = true
        updateNowPlayingInfo()
    }

    public func seek(to seconds: TimeInterval) {
        let target = max(0, min(seconds, duration))
        player.seek(to: CMTime(seconds: target, preferredTimescale: 600))
        currentTime = target
        persistCurrentPosition()
        updateNowPlayingInfo()
    }

    public func skip(by seconds: TimeInterval) {
        seek(to: currentTime + seconds)
    }

    public func next() {
        guard !queue.isEmpty, let libraryStore else { return }
        let nextIndex: Int
        if isShuffleEnabled {
            nextIndex = queue.indices.filter { $0 != queueIndex }.randomElement() ?? queueIndex
        } else {
            nextIndex = (queueIndex + 1) % queue.count
        }
        play(queue[nextIndex], queue: queue, library: libraryStore)
    }

    public func previous() {
        if currentTime > 3 {
            seek(to: 0)
            return
        }
        guard !queue.isEmpty, let libraryStore else { return }
        let previousIndex = (queueIndex - 1 + queue.count) % queue.count
        play(queue[previousIndex], queue: queue, library: libraryStore)
    }

    public func stop() {
        player.pause()
        player.replaceCurrentItem(with: nil)
        currentTrack = nil
        isPlaying = false
        currentTime = 0
        duration = 0
        updateNowPlayingInfo()
    }

    private func configureAudioSession() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.allowBluetoothA2DP])
            try session.setActive(true, options: [])
        } catch {
            // The player still works in the foreground; the UI can expose this through diagnostics.
        }
    }

    private func configureRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.isEnabled = true
        center.pauseCommand.isEnabled = true
        center.nextTrackCommand.isEnabled = true
        center.previousTrackCommand.isEnabled = true
        center.changePlaybackPositionCommand.isEnabled = true

        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.resume() }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.pause() }
            return .success
        }
        center.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.next() }
            return .success
        }
        center.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.previous() }
            return .success
        }
        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let event = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            Task { @MainActor in self?.seek(to: event.positionTime) }
            return .success
        }
    }

    private func observeAudioSession() {
        let center = NotificationCenter.default
        interruptionObserver = center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] notification in
            guard let self, let typeValue = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                  let type = AVAudioSession.InterruptionType(rawValue: typeValue) else { return }
            Task { @MainActor in
                if type == .ended, self.currentTrack != nil { self.configureAudioSession() }
            }
        }
        routeObserver = center.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { _ in }
    }

    private func installObservers(for item: AVPlayerItem) {
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
        endObserver = NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.handlePlaybackEnded() }
        }
        if let timeObserver { player.removeTimeObserver(timeObserver) }
        timeObserver = player.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.5, preferredTimescale: 600), queue: .main) { [weak self] time in
            guard let self else { return }
            Task { @MainActor in
                self.currentTime = time.seconds.isFinite ? time.seconds : 0
                self.persistCurrentPosition()
                self.updateNowPlayingInfo()
            }
        }
    }

    private func handlePlaybackEnded() {
        persistCurrentPosition(final: true)
        switch repeatMode {
        case .one:
            guard let track = currentTrack else { return }
            player.seek(to: .zero)
            player.play()
            currentTime = 0
            isPlaying = true
            updateNowPlayingInfo()
            _ = track
        case .all:
            next()
        case .off:
            if queueIndex + 1 < queue.count { next() } else { isPlaying = false; updateNowPlayingInfo() }
        }
    }

    private func persistCurrentPosition(final: Bool = false) {
        guard let id = currentTrack?.id else { return }
        let position = final ? 0 : currentTime
        currentTrack?.lastPosition = position
        if queue.indices.contains(queueIndex) { queue[queueIndex].lastPosition = position }
        onPositionChanged?(id, position)
    }

    private func updateNowPlayingInfo() {
        guard let track = currentTrack else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            return
        }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: track.displayTitle,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0
        ]
        if let artist = track.artist { info[MPMediaItemPropertyArtist] = artist }
        if let album = track.album { info[MPMediaItemPropertyAlbumTitle] = album }
        if duration > 0 { info[MPMediaItemPropertyPlaybackDuration] = duration }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
}
