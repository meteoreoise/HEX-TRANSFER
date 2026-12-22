import SwiftUI
import UIKit

public struct AudioPlayerView: View {
    @ObservedObject private var player: AudioPlayerService
    @ObservedObject private var store: AudioLibraryStore
    @Environment(\.dismiss) private var dismiss

    public init(player: AudioPlayerService, store: AudioLibraryStore) {
        _player = ObservedObject(wrappedValue: player)
        _store = ObservedObject(wrappedValue: store)
    }

    public var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                Spacer()
                if let track = player.currentTrack,
                   let artworkURL = store.artworkURL(for: track),
                   let artwork = UIImage(contentsOfFile: artworkURL.path) {
                    Image(uiImage: artwork)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 220, height: 220)
                        .clipShape(RoundedRectangle(cornerRadius: 20))
                } else {
                    Image(systemName: "waveform.circle.fill")
                        .font(.system(size: 108))
                        .foregroundStyle(.blue.gradient)
                }
                Text(player.currentTrack?.displayTitle ?? "لا يوجد ملف مشغل")
                    .font(.title2.weight(.semibold))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                Text(player.currentTrack?.artist ?? player.currentTrack?.filename ?? "")
                    .foregroundStyle(.secondary)

                VStack(spacing: 4) {
                    Slider(value: Binding(
                        get: { player.currentTime },
                        set: { player.seek(to: $0) }
                    ), in: 0...max(player.duration, 1))
                    HStack {
                        Text(formatPlayerTime(player.currentTime))
                        Spacer()
                        Text(formatPlayerTime(player.duration))
                    }
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                }
                .padding(.horizontal)

                HStack(spacing: 30) {
                    Button { player.skip(by: -15) } label: { Image(systemName: "gobackward.15") }
                    Button { player.previous() } label: { Image(systemName: "backward.fill") }
                    Button { player.togglePlayPause() } label: {
                        Image(systemName: player.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                            .font(.system(size: 62))
                    }
                    Button { player.next() } label: { Image(systemName: "forward.fill") }
                    Button { player.skip(by: 30) } label: { Image(systemName: "goforward.30") }
                }
                .font(.title2)

                HStack(spacing: 32) {
                    Button { player.isShuffleEnabled.toggle() } label: {
                        Image(systemName: "shuffle").foregroundStyle(player.isShuffleEnabled ? .blue : .secondary)
                    }
                    Button {
                        player.repeatMode = player.repeatMode == .off ? .all : (player.repeatMode == .all ? .one : .off)
                    } label: {
                        Image(systemName: player.repeatMode == .one ? "repeat.1" : "repeat")
                            .foregroundStyle(player.repeatMode == .off ? Color.secondary : Color.blue)
                    }
                }
                Spacer()
            }
            .padding()
            .navigationTitle("المشغّل")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("إغلاق") { dismiss() }
                }
            }
        }
    }
}

private func formatPlayerTime(_ value: TimeInterval) -> String {
    guard value.isFinite, value >= 0 else { return "0:00" }
    let total = Int(value)
    return String(format: "%d:%02d", total / 60, total % 60)
}
