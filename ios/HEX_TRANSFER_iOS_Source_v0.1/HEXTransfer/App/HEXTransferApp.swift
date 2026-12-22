import SwiftUI

@main
struct HEXTransferApp: App {
    @StateObject private var libraryStore = AudioLibraryStore()
    @StateObject private var player = AudioPlayerService()

    var body: some Scene {
        WindowGroup {
            HEXTransferRootView(libraryStore: libraryStore, player: player)
        }
    }
}

private struct HEXTransferRootView: View {
    @ObservedObject var libraryStore: AudioLibraryStore
    @ObservedObject var player: AudioPlayerService
    @Environment(\.scenePhase) private var scenePhase
    @State private var importer: AudioImportCoordinator?
    @State private var audioBridge: HEXTransferAudioBridge?

    var body: some View {
        AudioLibraryView(
            store: libraryStore,
            player: player,
            importer: importer ?? AudioImportCoordinator(store: libraryStore)
        )
        .onAppear {
            let coordinator = AudioImportCoordinator(store: libraryStore)
            importer = coordinator
            audioBridge = HEXTransferAudioBridge(store: libraryStore)
            player.onPositionChanged = { [weak libraryStore] id, position in
                libraryStore?.updatePlaybackPosition(for: id, position: position)
            }
            Task { await coordinator.importPendingShareItems() }
        }
        .onOpenURL { url in
            Task { await (importer ?? AudioImportCoordinator(store: libraryStore)).handleOpenIn(url: url) }
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active {
                Task { await (importer ?? AudioImportCoordinator(store: libraryStore)).importPendingShareItems() }
            }
        }
    }
}
