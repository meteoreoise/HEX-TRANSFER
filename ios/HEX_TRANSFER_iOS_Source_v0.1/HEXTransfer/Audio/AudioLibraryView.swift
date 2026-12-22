import SwiftUI
import UIKit
import UniformTypeIdentifiers

public struct AudioLibraryView: View {
    @ObservedObject private var store: AudioLibraryStore
    @ObservedObject private var player: AudioPlayerService
    @ObservedObject private var importer: AudioImportCoordinator
    private let sender: HEXTransferAudioFileSender?

    @State private var searchText = ""
    @State private var filter: AudioLibraryFilter = .all
    @State private var showingImporter = false
    @State private var selectedTrack: AudioTrack?
    @State private var showingRename = false
    @State private var renameText = ""
    @State private var showingPlaylistName = false
    @State private var playlistName = ""
    @State private var showingError = false
    @State private var showingPlayer = false
    @State private var sort: AudioSortOption = .newest

    public init(store: AudioLibraryStore, player: AudioPlayerService, importer: AudioImportCoordinator, sender: HEXTransferAudioFileSender? = nil) {
        _store = ObservedObject(wrappedValue: store)
        _player = ObservedObject(wrappedValue: player)
        _importer = ObservedObject(wrappedValue: importer)
        self.sender = sender
    }

    private var filteredTracks: [AudioTrack] {
        let result = store.tracks.filter { track in
            let matchesFilter = filter == .all || (filter == .favorites && track.isFavorite)
            let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            let matchesSearch = query.isEmpty || [track.filename, track.title, track.artist, track.album]
                .compactMap { $0?.localizedCaseInsensitiveContains(query) }
                .contains(true)
            return matchesFilter && matchesSearch
        }
        switch sort {
        case .newest: return result.sorted { $0.importedAt > $1.importedAt }
        case .oldest: return result.sorted { $0.importedAt < $1.importedAt }
        case .name: return result.sorted { $0.displayTitle.localizedCaseInsensitiveCompare($1.displayTitle) == .orderedAscending }
        case .duration: return result.sorted { ($0.duration ?? 0) < ($1.duration ?? 0) }
        }
    }

    public var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("التصفية", selection: $filter) {
                    ForEach(AudioLibraryFilter.allCases, id: \.self) { item in
                        Text(item.title).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.top, 8)

                if filteredTracks.isEmpty {
                    ContentUnavailableView("لا توجد ملفات صوتية", systemImage: "music.note.list", description: Text("استورد ملفاً من Files أو من تطبيق آخر لإضافته إلى المكتبة."))
                } else {
                    List {
                        ForEach(filteredTracks) { track in
                            AudioTrackRow(track: track, artworkURL: store.artworkURL(for: track), isPlaying: player.currentTrack?.id == track.id && player.isPlaying)
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    player.play(track, queue: filteredTracks, library: store)
                                }
                                .contextMenu {
                                    Button(track.isFavorite ? "إزالة من المفضلة" : "إضافة إلى المفضلة") {
                                        try? store.toggleFavorite(track)
                                    }
                                    Button("إعادة تسمية") {
                                        selectedTrack = track
                                        renameText = track.filename
                                        showingRename = true
                                    }
                                    Button("إنشاء قائمة تشغيل من الملف") {
                                        selectedTrack = track
                                        showingPlaylistName = true
                                    }
                                    if sender != nil {
                                        Button("إرسال إلى Windows") {
                                            Task {
                                                do { try await sender?.sendAudioFile(at: store.fileURL(for: track)) }
                                                catch { importer.report(error: error) }
                                            }
                                        }
                                    }
                                    Button("حذف", role: .destructive) {
                                        try? store.delete(track)
                                    }
                                }
                        }
                        .onDelete { offsets in
                            for index in offsets {
                                try? store.delete(filteredTracks[index])
                            }
                        }
                    }
                    .listStyle(.plain)
                }

                if player.currentTrack != nil {
                    AudioMiniPlayerView(player: player) { showingPlayer = true }
                }
            }
            .navigationTitle("HEX AUDIO PLAYER")
            .searchable(text: $searchText, prompt: "البحث في المكتبة")
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button { showingImporter = true } label: { Label("استيراد", systemImage: "plus") }
                    Menu {
                        Button("قائمة تشغيل جديدة") { showingPlaylistName = true; selectedTrack = nil }
                        Button("تبديل العشوائي") { player.isShuffleEnabled.toggle() }
                        Picker("الترتيب", selection: $sort) {
                            Text("الأحدث أولاً").tag(AudioSortOption.newest)
                            Text("الأقدم أولاً").tag(AudioSortOption.oldest)
                            Text("حسب الاسم").tag(AudioSortOption.name)
                            Text("حسب المدة").tag(AudioSortOption.duration)
                        }
                        Picker("التكرار", selection: $player.repeatMode) {
                            Text("بدون تكرار").tag(AudioRepeatMode.off)
                            Text("تكرار الكل").tag(AudioRepeatMode.all)
                            Text("تكرار الملف").tag(AudioRepeatMode.one)
                        }
                    } label: {
                        Label("خيارات", systemImage: "ellipsis.circle")
                    }
                }
            }
            .fileImporter(isPresented: $showingImporter, allowedContentTypes: [.audio], allowsMultipleSelection: true) { result in
                switch result {
                case .success(let urls):
                    Task { await importer.importFiles(urls) }
                case .failure(let error):
                    importer.report(error: error)
                }
            }
            .sheet(isPresented: $showingRename) {
                RenameTrackSheet(name: $renameText) {
                    if let selectedTrack { try? store.rename(selectedTrack, to: renameText) }
                    showingRename = false
                }
            }
            .alert("قائمة تشغيل جديدة", isPresented: $showingPlaylistName) {
                TextField("اسم القائمة", text: $playlistName)
                Button("إنشاء") {
                    if let playlist = try? store.createPlaylist(named: playlistName), let selectedTrack {
                        try? store.add(selectedTrack, to: playlist)
                    }
                    playlistName = ""
                }
                Button("إلغاء", role: .cancel) { playlistName = "" }
            }
            .alert("تعذر استيراد الملف", isPresented: $showingError) {
                Button("حسناً", role: .cancel) { importer.clearError() }
            } message: {
                Text(importer.lastError ?? "حدث خطأ غير معروف.")
            }
            .sheet(isPresented: $showingPlayer) {
                AudioPlayerView(player: player, store: store)
            }
            .onChange(of: importer.lastError) { error in
                showingError = error != nil
            }
        }
    }
}

private enum AudioLibraryFilter: CaseIterable {
    case all
    case favorites

    var title: String { self == .all ? "الكل" : "المفضلة" }
}

private enum AudioSortOption: Hashable {
    case newest
    case oldest
    case name
    case duration
}

private struct AudioTrackRow: View {
    let track: AudioTrack
    let artworkURL: URL?
    let isPlaying: Bool

    var body: some View {
        HStack(spacing: 12) {
            AudioArtworkView(url: artworkURL, size: 42, fallback: isPlaying ? "waveform.circle.fill" : "music.note.circle.fill")
            VStack(alignment: .leading, spacing: 3) {
                Text(track.displayTitle).lineLimit(1)
                Text([track.artist, track.filename].compactMap { $0 }.joined(separator: " • "))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            if track.isFavorite { Image(systemName: "heart.fill").foregroundStyle(.pink) }
            Text(formatDuration(track.duration))
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 5)
    }
}

private struct AudioArtworkView: View {
    let url: URL?
    let size: CGFloat
    let fallback: String

    var body: some View {
        Group {
            if let url, let image = UIImage(contentsOfFile: url.path) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Image(systemName: fallback)
                    .font(.system(size: size * 0.55))
                    .foregroundStyle(.secondary)
                    .frame(width: size, height: size)
                    .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

private struct RenameTrackSheet: View {
    @Binding var name: String
    let onSave: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form { TextField("اسم الملف", text: $name) }
                .navigationTitle("إعادة تسمية")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("إلغاء") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) { Button("حفظ") { onSave(); dismiss() } }
                }
        }
        .presentationDetents([.medium])
    }
}

public struct AudioMiniPlayerView: View {
    @ObservedObject private var player: AudioPlayerService
    private let onOpen: () -> Void

    public init(player: AudioPlayerService, onOpen: @escaping () -> Void = {}) {
        _player = ObservedObject(wrappedValue: player)
        self.onOpen = onOpen
    }

    public var body: some View {
        VStack(spacing: 6) {
            HStack {
                VStack(alignment: .leading) {
                    Text(player.currentTrack?.displayTitle ?? "")
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                    Text(player.currentTrack?.artist ?? player.currentTrack?.filename ?? "")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                Button(action: onOpen) { Image(systemName: "arrow.up.left.and.arrow.down.right") }
                Button { player.previous() } label: { Image(systemName: "backward.fill") }
                Button { player.togglePlayPause() } label: { Image(systemName: player.isPlaying ? "pause.fill" : "play.fill") }
                Button { player.next() } label: { Image(systemName: "forward.fill") }
            }
            .padding(.horizontal)
            ProgressView(value: player.duration > 0 ? player.currentTime / player.duration : 0)
                .padding(.horizontal)
        }
        .padding(.vertical, 8)
        .background(.thinMaterial)
    }
}

private func formatDuration(_ duration: TimeInterval?) -> String {
    guard let duration, duration.isFinite else { return "—" }
    let total = Int(duration)
    return String(format: "%d:%02d", total / 60, total % 60)
}
