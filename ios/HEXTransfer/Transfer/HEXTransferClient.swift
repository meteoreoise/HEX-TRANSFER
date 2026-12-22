import CryptoKit
import Combine
import Foundation

@MainActor
public final class HEXTransferClient: NSObject, ObservableObject, HEXTransferAudioFileSender {
    @Published public private(set) var connection: HEXTransferConnection?
    @Published public private(set) var isConnected = false
    @Published public private(set) var progress: TransferProgress?

    private let session: URLSession
    private let chunkSize = 4 * 1024 * 1024

    public override init() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.waitsForConnectivity = true
        configuration.timeoutIntervalForRequest = 60
        configuration.timeoutIntervalForResource = 60 * 60 * 24
        self.session = URLSession(configuration: configuration)
        super.init()
    }

    public func connect(_ connection: HEXTransferConnection) async throws {
        guard connection.baseURL != nil else { throw HEXTransferClientError.unsupportedURL }
        self.connection = connection
        _ = try await request(path: "/api/health", method: "GET", body: nil, requiresToken: false)
        isConnected = true
    }

    public func disconnect() {
        isConnected = false
        connection = nil
        progress = nil
    }

    public func listSharedFiles() async throws -> [RemoteFile] {
        let data = try await request(path: "/api/files", method: "GET", body: nil)
        return try JSONDecoder().decode(FileListResponse.self, from: data).files
    }

    public func upload(fileURL: URL, progressHandler: ((TransferProgress) -> Void)? = nil) async throws {
        guard let connection else { throw HEXTransferClientError.notConnected }
        let hasScope = fileURL.startAccessingSecurityScopedResource()
        defer { if hasScope { fileURL.stopAccessingSecurityScopedResource() } }
        guard FileManager.default.fileExists(atPath: fileURL.path) else { throw HEXTransferClientError.fileNotFound }

        let values = try fileURL.resourceValues(forKeys: [.fileSizeKey])
        let totalSize = Int64(values.fileSize ?? 0)
        let digest = try sha256Hex(fileURL: fileURL)
        let startBody = try JSONEncoder().encode(StartUploadRequest(
            filename: fileURL.lastPathComponent,
            size: totalSize,
            sha256: digest,
            mimeType: fileURL.pathExtension
        ))
        let startData = try await request(path: "/api/uploads/start", method: "POST", body: startBody)
        let sessionInfo = try JSONDecoder().decode(UploadSession.self, from: startData)
        let startedAt = Date()
        var offset = sessionInfo.offset
        let handle = try FileHandle(forReadingFrom: fileURL)
        defer { try? handle.close() }
        if offset > 0 { try handle.seek(toOffset: UInt64(offset)) }

        while offset < totalSize {
            let chunk = try handle.read(upToCount: chunkSize) ?? Data()
            if chunk.isEmpty { break }
            let responseData = try await request(
                path: "/api/uploads/\(sessionInfo.uploadID)?offset=\(offset)",
                method: "PUT",
                body: chunk
            )
            let response = try JSONDecoder().decode(ChunkResponse.self, from: responseData)
            offset = Int64(response.nextOffset)
            let elapsed = max(Date().timeIntervalSince(startedAt), 0.001)
            let state = TransferProgress(filename: fileURL.lastPathComponent, completedBytes: offset, totalBytes: totalSize, speedBytesPerSecond: Double(offset) / elapsed)
            progress = state
            progressHandler?(state)
        }

        _ = try await request(path: "/api/uploads/\(sessionInfo.uploadID)/complete", method: "POST", body: nil)
        progress = nil
        _ = connection
    }

    public func download(_ remoteFile: RemoteFile, to destinationURL: URL, progressHandler: ((TransferProgress) -> Void)? = nil) async throws {
        guard let connection, let baseURL = connection.baseURL else { throw HEXTransferClientError.notConnected }
        var request = URLRequest(url: baseURL.appendingPathComponent("api/files/\(remoteFile.name)"))
        request.httpMethod = "GET"
        request.setValue(connection.token, forHTTPHeaderField: "X-HEX-Token")
        let (bytes, response) = try await session.bytes(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else { throw HEXTransferClientError.invalidResponse }
        FileManager.default.createFile(atPath: destinationURL.path, contents: nil)
        let handle = try FileHandle(forWritingTo: destinationURL)
        defer { try? handle.close() }
        var buffer = Data()
        var completed: Int64 = 0
        let startedAt = Date()
        for try await byte in bytes {
            buffer.append(byte)
            if buffer.count >= chunkSize {
                try handle.write(contentsOf: buffer)
                completed += Int64(buffer.count)
                buffer.removeAll(keepingCapacity: true)
                let elapsed = max(Date().timeIntervalSince(startedAt), 0.001)
                let state = TransferProgress(filename: remoteFile.name, completedBytes: completed, totalBytes: remoteFile.size, speedBytesPerSecond: Double(completed) / elapsed)
                progress = state
                progressHandler?(state)
            }
        }
        if !buffer.isEmpty {
            try handle.write(contentsOf: buffer)
            completed += Int64(buffer.count)
        }
        progress = nil
        _ = connection
    }

    public func sendAudioFile(at url: URL) async throws {
        try await upload(fileURL: url)
    }

    private func request(path: String, method: String, body: Data?, requiresToken: Bool = true) async throws -> Data {
        guard let connection, let baseURL = connection.baseURL else { throw HEXTransferClientError.notConnected }
        guard let url = URL(string: path, relativeTo: baseURL) else { throw HEXTransferClientError.unsupportedURL }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.httpBody = body
        if requiresToken { request.setValue(connection.token, forHTTPHeaderField: "X-HEX-Token") }
        if body != nil { request.setValue("application/json", forHTTPHeaderField: "Content-Type") }
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw HEXTransferClientError.invalidResponse }
        guard (200..<300).contains(http.statusCode) else {
            let message = String(data: data, encoding: .utf8) ?? "فشل طلب النقل (HTTP \(http.statusCode))."
            throw HEXTransferClientError.server(message)
        }
        return data
    }

    private func sha256Hex(fileURL: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: fileURL)
        defer { try? handle.close() }
        var hasher = SHA256()
        while true {
            let chunk = try handle.read(upToCount: chunkSize) ?? Data()
            if chunk.isEmpty { break }
            hasher.update(data: chunk)
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    private struct FileListResponse: Decodable { let files: [RemoteFile] }
    private struct StartUploadRequest: Encodable {
        let filename: String
        let size: Int64
        let sha256: String
        let mimeType: String
        enum CodingKeys: String, CodingKey { case filename, size, sha256; case mimeType = "mime_type" }
    }
    private struct UploadSession: Decodable {
        let uploadID: String
        let offset: Int64
        enum CodingKeys: String, CodingKey { case offset; case uploadID = "upload_id" }
    }
    private struct ChunkResponse: Decodable {
        let nextOffset: Int64
        enum CodingKeys: String, CodingKey { case nextOffset = "next_offset" }
    }
}
