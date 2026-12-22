import Foundation
import UniformTypeIdentifiers

public protocol HEXTransferAudioFileSender: AnyObject {
    func sendAudioFile(at url: URL) async throws
}

public enum HEXTransferAudioEvents {
    public static let receivedFile = Notification.Name("HEXTransfer.didReceiveFile")
    public static let fileURLKey = "fileURL"
}

@MainActor
public final class HEXTransferAudioBridge {
    private let store: AudioLibraryStore
    private var observer: NSObjectProtocol?

    public init(store: AudioLibraryStore) {
        self.store = store
        observer = NotificationCenter.default.addObserver(
            forName: HEXTransferAudioEvents.receivedFile,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let url = notification.userInfo?[HEXTransferAudioEvents.fileURLKey] as? URL else { return }
            Task { @MainActor in await self?.handleReceivedFile(url) }
        }
    }

    deinit {
        if let observer { NotificationCenter.default.removeObserver(observer) }
    }

    public func handleReceivedFile(_ url: URL) async {
        guard let type = UTType(filenameExtension: url.pathExtension), type.conforms(to: .audio) else { return }
        _ = try? await store.importReceivedAudio(from: url)
    }
}
