import SwiftUI

@main
struct HEXTransferApp: App {
    @StateObject private var libraryStore = AudioLibraryStore()
    @StateObject private var player = AudioPlayerService()
    @StateObject private var transferClient = HEXTransferClient()

    var body: some Scene {
        WindowGroup {
            HEXTransferRootView(libraryStore: libraryStore, player: player, transferClient: transferClient)
        }
    }
}

private struct HEXTransferRootView: View {
    @ObservedObject var libraryStore: AudioLibraryStore
    @ObservedObject var player: AudioPlayerService
    @ObservedObject var transferClient: HEXTransferClient
    @Environment(\.scenePhase) private var scenePhase
    @State private var importer: AudioImportCoordinator?
    @State private var audioBridge: HEXTransferAudioBridge?

    var body: some View {
        HEXTransferMainView(
            libraryStore: libraryStore,
            player: player,
            transferClient: transferClient,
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

private struct HEXTransferMainView: View {
    @ObservedObject var libraryStore: AudioLibraryStore
    @ObservedObject var player: AudioPlayerService
    @ObservedObject var transferClient: HEXTransferClient
    @ObservedObject var importer: AudioImportCoordinator

    var body: some View {
        TabView {
            AudioLibraryView(store: libraryStore, player: player, importer: importer, sender: transferClient)
                .tabItem { Label("الصوتيات", systemImage: "music.note.list") }
            TransferDashboardView(client: transferClient)
                .tabItem { Label("النقل", systemImage: "arrow.up.arrow.down") }
        }
    }
}
