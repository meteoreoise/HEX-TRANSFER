import Foundation
import Combine
import UniformTypeIdentifiers

@MainActor
public final class AudioImportCoordinator: ObservableObject {
    @Published public private(set) var lastError: String?

    private let store: AudioLibraryStore
    private let fileManager: FileManager

    public init(store: AudioLibraryStore, fileManager: FileManager = .default) {
        self.store = store
        self.fileManager = fileManager
    }

    public func importFiles(_ urls: [URL], source: AudioImportSource = .files) async {
        for url in urls {
            do {
                _ = try await store.importAudio(from: url, source: source)
            } catch {
                lastError = error.localizedDescription
            }
        }
    }

    public func handleOpenIn(url: URL) async {
        await importFiles([url], source: .openIn)
    }

    public func importPendingShareItems() async {
        guard let container = fileManager.containerURL(forSecurityApplicationGroupIdentifier: HEXTransferAppGroup.identifier) else { return }
        let inbox = container.appendingPathComponent("IncomingAudio", isDirectory: true)
        guard let urls = try? fileManager.contentsOfDirectory(at: inbox, includingPropertiesForKeys: nil) else { return }
        for url in urls where isAudio(url) {
            await importFiles([url], source: .shareSheet)
            try? fileManager.removeItem(at: url)
        }
    }

    public func clearError() {
        lastError = nil
    }

    public func report(error: Error) {
        lastError = error.localizedDescription
    }

    private func isAudio(_ url: URL) -> Bool {
        guard let type = UTType(filenameExtension: url.pathExtension) else { return false }
        return type.conforms(to: .audio)
    }
}

public enum HEXTransferAppGroup {
    // Replace this value with the App Group configured in the Apple Developer portal.
    public static let identifier = "group.com.y785.hextransfer"
}
