import Foundation

public enum AudioImportSource: String, Codable, Sendable {
    case files
    case shareSheet
    case openIn
    case windowsTransfer
}

public enum AudioRepeatMode: String, CaseIterable, Codable, Hashable, Sendable {
    case off
    case all
    case one
}

public struct AudioTrack: Identifiable, Codable, Hashable, Sendable {
    public let id: UUID
    public var filename: String
    public var relativePath: String
    public var artworkPath: String?
    public var duration: TimeInterval?
    public var fileSize: Int64
    public var fileType: String
    public var title: String?
    public var artist: String?
    public var album: String?
    public var source: AudioImportSource
    public var importedAt: Date
    public var lastPosition: TimeInterval
    public var isFavorite: Bool

    public init(
        id: UUID = UUID(),
        filename: String,
        relativePath: String,
        artworkPath: String? = nil,
        duration: TimeInterval? = nil,
        fileSize: Int64,
        fileType: String,
        title: String? = nil,
        artist: String? = nil,
        album: String? = nil,
        source: AudioImportSource,
        importedAt: Date = .now,
        lastPosition: TimeInterval = 0,
        isFavorite: Bool = false
    ) {
        self.id = id
        self.filename = filename
        self.relativePath = relativePath
        self.artworkPath = artworkPath
        self.duration = duration
        self.fileSize = fileSize
        self.fileType = fileType
        self.title = title
        self.artist = artist
        self.album = album
        self.source = source
        self.importedAt = importedAt
        self.lastPosition = lastPosition
        self.isFavorite = isFavorite
    }

    public var displayTitle: String {
        title?.isEmpty == false ? title! : filename
    }
}

public struct AudioPlaylist: Identifiable, Codable, Hashable, Sendable {
    public let id: UUID
    public var name: String
    public var trackIDs: [UUID]
    public var createdAt: Date

    public init(id: UUID = UUID(), name: String, trackIDs: [UUID] = [], createdAt: Date = .now) {
        self.id = id
        self.name = name
        self.trackIDs = trackIDs
        self.createdAt = createdAt
    }
}

public struct AudioLibrarySnapshot: Codable, Sendable {
    public var tracks: [AudioTrack]
    public var playlists: [AudioPlaylist]

    public init(tracks: [AudioTrack] = [], playlists: [AudioPlaylist] = []) {
        self.tracks = tracks
        self.playlists = playlists
    }
}

public enum AudioLibraryError: LocalizedError {
    case unsupportedFile
    case sourceUnavailable
    case duplicateFile
    case fileNotFound
    case invalidLibraryPath
    case importFailed(String)

    public var errorDescription: String? {
        switch self {
        case .unsupportedFile:
            return "صيغة الملف الصوتي غير مدعومة."
        case .sourceUnavailable:
            return "تعذر الوصول إلى الملف المصدر."
        case .duplicateFile:
            return "الملف موجود بالفعل في مكتبة الصوتيات."
        case .fileNotFound:
            return "لم يتم العثور على الملف الصوتي."
        case .invalidLibraryPath:
            return "مسار مكتبة الصوتيات غير صالح."
        case .importFailed(let message):
            return "تعذر استيراد الملف: \(message)"
        }
    }
}
