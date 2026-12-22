import CryptoKit
import Combine
import Foundation
import UniformTypeIdentifiers

@MainActor
public final class AudioLibraryStore: ObservableObject {
    @Published public private(set) var tracks: [AudioTrack] = []
    @Published public private(set) var playlists: [AudioPlaylist] = []
    @Published public private(set) var isImporting = false

    private let fileManager: FileManager
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder
    private let snapshotFilename = "audio-library.json"

    public init(fileManager: FileManager = .default) {
        self.fileManager = fileManager
        self.encoder = JSONEncoder()
        self.decoder = JSONDecoder()
        encoder.dateEncodingStrategy = .iso8601
        decoder.dateDecodingStrategy = .iso8601

        do {
            try createLibraryDirectories()
            loadSnapshot()
        } catch {
            // The UI remains usable and will show an empty library until the next successful save.
        }
    }

    public var libraryDirectory: URL {
        fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("HEXTransfer/AudioLibrary", isDirectory: true)
    }

    private var artworkDirectory: URL {
        libraryDirectory.appendingPathComponent("Artwork", isDirectory: true)
    }

    private var snapshotURL: URL {
        libraryDirectory.appendingPathComponent(snapshotFilename)
    }

    public func fileURL(for track: AudioTrack) -> URL {
        libraryDirectory.appendingPathComponent(track.relativePath)
    }

    public func artworkURL(for track: AudioTrack) -> URL? {
        guard let path = track.artworkPath else { return nil }
        return libraryDirectory.appendingPathComponent(path)
    }

    public func importAudio(from sourceURL: URL, source: AudioImportSource) async throws -> AudioTrack {
        guard sourceURL.isFileURL, fileManager.fileExists(atPath: sourceURL.path) else {
            throw AudioLibraryError.sourceUnavailable
        }

        let hasSecurityScope = sourceURL.startAccessingSecurityScopedResource()
        defer {
            if hasSecurityScope { sourceURL.stopAccessingSecurityScopedResource() }
        }

        guard isSupportedAudioURL(sourceURL) else { throw AudioLibraryError.unsupportedFile }
        isImporting = true
        defer { isImporting = false }

        let digestString = try sha256Hex(of: sourceURL)

        if tracks.contains(where: { $0.relativePath.hasPrefix(digestString) }) {
            throw AudioLibraryError.duplicateFile
        }

        let id = UUID()
        let safeName = sanitizedFilename(sourceURL.lastPathComponent)
        let destinationName = "\(digestString)-\(id.uuidString)-\(safeName)"
        let destinationURL = libraryDirectory.appendingPathComponent(destinationName)

        do {
            try fileManager.copyItem(at: sourceURL, to: destinationURL)
            let metadata = await AudioMetadataService.extract(from: destinationURL)
            let artworkPath = try persistArtwork(metadata.artworkData, trackID: id)
            let size = (try? destinationURL.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Int64.init) ?? 0
            let track = AudioTrack(
                id: id,
                filename: safeName,
                relativePath: destinationName,
                artworkPath: artworkPath,
                duration: metadata.duration,
                fileSize: size,
                fileType: sourceURL.pathExtension.lowercased(),
                title: metadata.title,
                artist: metadata.artist,
                album: metadata.album,
                source: source
            )
            tracks.insert(track, at: 0)
            try saveSnapshot()
            return track
        } catch {
            try? fileManager.removeItem(at: destinationURL)
            throw AudioLibraryError.importFailed(error.localizedDescription)
        }
    }

    public func importReceivedAudio(from sourceURL: URL) async throws -> AudioTrack {
        try await importAudio(from: sourceURL, source: .windowsTransfer)
    }

    public func rename(_ track: AudioTrack, to newName: String) throws {
        guard let index = tracks.firstIndex(where: { $0.id == track.id }) else { throw AudioLibraryError.fileNotFound }
        let cleanName = sanitizedFilename(newName)
        guard !cleanName.isEmpty else { throw AudioLibraryError.importFailed("اسم الملف فارغ") }
        let currentURL = fileURL(for: track)
        let nextFilename = cleanName.contains(".") ? cleanName : "\(cleanName).\(track.fileType)"
        let digestPrefix = track.relativePath.split(separator: "-").first.map(String.init) ?? track.id.uuidString
        let nextRelativePath = "\(digestPrefix)-\(track.id.uuidString)-\(nextFilename)"
        let nextURL = libraryDirectory.appendingPathComponent(nextRelativePath)
        try fileManager.moveItem(at: currentURL, to: nextURL)
        tracks[index].filename = nextFilename
        tracks[index].relativePath = nextRelativePath
        try saveSnapshot()
    }

    public func delete(_ track: AudioTrack) throws {
        guard let index = tracks.firstIndex(where: { $0.id == track.id }) else { throw AudioLibraryError.fileNotFound }
        try? fileManager.removeItem(at: fileURL(for: track))
        if let artworkURL = artworkURL(for: track) { try? fileManager.removeItem(at: artworkURL) }
        tracks.remove(at: index)
        for playlistIndex in playlists.indices {
            playlists[playlistIndex].trackIDs.removeAll { $0 == track.id }
        }
        try saveSnapshot()
    }

    public func toggleFavorite(_ track: AudioTrack) throws {
        guard let index = tracks.firstIndex(where: { $0.id == track.id }) else { throw AudioLibraryError.fileNotFound }
        tracks[index].isFavorite.toggle()
        try saveSnapshot()
    }

    public func updatePlaybackPosition(for trackID: UUID, position: TimeInterval) {
        guard let index = tracks.firstIndex(where: { $0.id == trackID }) else { return }
        tracks[index].lastPosition = max(0, position)
        try? saveSnapshot()
    }

    public func createPlaylist(named name: String) throws -> AudioPlaylist {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanName.isEmpty else { throw AudioLibraryError.importFailed("اسم القائمة فارغ") }
        let playlist = AudioPlaylist(name: cleanName)
        playlists.append(playlist)
        try saveSnapshot()
        return playlist
    }

    public func add(_ track: AudioTrack, to playlist: AudioPlaylist) throws {
        guard let index = playlists.firstIndex(where: { $0.id == playlist.id }) else { return }
        if !playlists[index].trackIDs.contains(track.id) {
            playlists[index].trackIDs.append(track.id)
            try saveSnapshot()
        }
    }

    public func remove(_ track: AudioTrack, from playlist: AudioPlaylist) throws {
        guard let index = playlists.firstIndex(where: { $0.id == playlist.id }) else { return }
        playlists[index].trackIDs.removeAll { $0 == track.id }
        try saveSnapshot()
    }

    private func createLibraryDirectories() throws {
        try fileManager.createDirectory(at: libraryDirectory, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: artworkDirectory, withIntermediateDirectories: true)
    }

    private func loadSnapshot() {
        guard let data = try? Data(contentsOf: snapshotURL),
              let snapshot = try? decoder.decode(AudioLibrarySnapshot.self, from: data) else { return }
        tracks = snapshot.tracks.filter { fileManager.fileExists(atPath: fileURL(for: $0).path) }
        playlists = snapshot.playlists
    }

    private func saveSnapshot() throws {
        try createLibraryDirectories()
        let snapshot = AudioLibrarySnapshot(tracks: tracks, playlists: playlists)
        let data = try encoder.encode(snapshot)
        try data.write(to: snapshotURL, options: .atomic)
    }

    private func persistArtwork(_ data: Data?, trackID: UUID) throws -> String? {
        guard let data, !data.isEmpty else { return nil }
        let relativePath = "Artwork/\(trackID.uuidString).jpg"
        try data.write(to: libraryDirectory.appendingPathComponent(relativePath), options: .atomic)
        return relativePath
    }

    private func isSupportedAudioURL(_ url: URL) -> Bool {
        guard let type = UTType(filenameExtension: url.pathExtension) else { return false }
        return type.conforms(to: .audio)
    }

    private func sanitizedFilename(_ filename: String) -> String {
        let name = filename.trimmingCharacters(in: .whitespacesAndNewlines)
        let invalid = CharacterSet(charactersIn: "/\\:\0")
        return name.components(separatedBy: invalid).joined(separator: "_")
    }

    private func sha256Hex(of url: URL) throws -> String {
        guard let handle = try? FileHandle(forReadingFrom: url) else { throw AudioLibraryError.sourceUnavailable }
        defer { try? handle.close() }

        var hasher = SHA256()
        while true {
            let chunk = try handle.read(upToCount: 1024 * 1024) ?? Data()
            if chunk.isEmpty { break }
            hasher.update(data: chunk)
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }
}
