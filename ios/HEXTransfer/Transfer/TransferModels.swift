import Foundation

public struct HEXTransferConnection: Codable, Hashable, Sendable {
    public var scheme: String
    public var host: String
    public var port: Int
    public var token: String

    public init(scheme: String = "http", host: String, port: Int = 8765, token: String) {
        self.scheme = scheme
        self.host = host
        self.port = port
        self.token = token
    }

    public var baseURL: URL? {
        URL(string: "\(scheme)://\(host):\(port)")
    }

    public init(pairingPayload: String) throws {
        guard let data = pairingPayload.data(using: .utf8) else { throw HEXTransferClientError.invalidPairingPayload }
        let payload = try JSONDecoder().decode(PairingPayload.self, from: data)
        guard payload.app == "HEX TRANSFER" else { throw HEXTransferClientError.invalidPairingPayload }
        self.init(scheme: payload.tls ? "https" : "http", host: payload.host, port: payload.port, token: payload.token)
    }

    private struct PairingPayload: Decodable {
        let app: String
        let host: String
        let port: Int
        let token: String
        let tls: Bool
    }
}

public struct RemoteFile: Codable, Identifiable, Hashable, Sendable {
    public var id: String { name }
    public let name: String
    public let size: Int64
    public let mimeType: String?
    public let modifiedAt: String?

    enum CodingKeys: String, CodingKey {
        case name, size
        case mimeType = "mime_type"
        case modifiedAt = "modified_at"
    }
}

public struct TransferProgress: Sendable {
    public let filename: String
    public let completedBytes: Int64
    public let totalBytes: Int64
    public let speedBytesPerSecond: Double

    public var fractionCompleted: Double {
        totalBytes > 0 ? min(1, Double(completedBytes) / Double(totalBytes)) : 0
    }
}

public enum HEXTransferClientError: LocalizedError {
    case notConnected
    case invalidPairingPayload
    case invalidResponse
    case server(String)
    case fileNotFound
    case unsupportedURL

    public var errorDescription: String? {
        switch self {
        case .notConnected: return "لا يوجد اتصال بكمبيوتر HEX TRANSFER."
        case .invalidPairingPayload: return "بيانات QR أو الاقتران غير صالحة."
        case .invalidResponse: return "استجابة الخادم غير صالحة."
        case .server(let message): return message
        case .fileNotFound: return "لم يتم العثور على الملف."
        case .unsupportedURL: return "عنوان الاتصال غير صالح."
        }
    }
}
