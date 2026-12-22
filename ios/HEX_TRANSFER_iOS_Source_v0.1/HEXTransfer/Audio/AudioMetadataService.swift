import AVFoundation
import Foundation

public struct ExtractedAudioMetadata: Sendable {
    public var duration: TimeInterval?
    public var title: String?
    public var artist: String?
    public var album: String?
    public var artworkData: Data?

    public init(duration: TimeInterval? = nil, title: String? = nil, artist: String? = nil, album: String? = nil, artworkData: Data? = nil) {
        self.duration = duration
        self.title = title
        self.artist = artist
        self.album = album
        self.artworkData = artworkData
    }
}

public enum AudioMetadataService {
    public static func extract(from url: URL) async -> ExtractedAudioMetadata {
        let asset = AVURLAsset(url: url)
        let duration = try? await asset.load(.duration)
        let commonMetadata = (try? await asset.load(.commonMetadata)) ?? []

        var result = ExtractedAudioMetadata(
            duration: duration.flatMap { $0.isNumeric && $0.isValid ? $0.seconds : nil }
        )

        for item in commonMetadata {
            guard let key = item.commonKey?.rawValue else { continue }
            let value = try? await item.load(.value)

            switch key {
            case AVMetadataKey.commonKeyTitle.rawValue:
                result.title = stringValue(value)
            case AVMetadataKey.commonKeyArtist.rawValue:
                result.artist = stringValue(value)
            case AVMetadataKey.commonKeyAlbumName.rawValue:
                result.album = stringValue(value)
            case AVMetadataKey.commonKeyArtwork.rawValue:
                result.artworkData = value as? Data
            default:
                continue
            }
        }

        return result
    }

    private static func stringValue(_ value: Any?) -> String? {
        if let value = value as? String { return value }
        if let value = value as? NSString { return value as String }
        return nil
    }
}
