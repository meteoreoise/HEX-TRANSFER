import UIKit
import UniformTypeIdentifiers

final class ShareViewController: UIViewController {
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        handleInputItems()
    }

    private func handleInputItems() {
        guard let extensionItem = extensionContext?.inputItems.first as? NSExtensionItem,
              let providers = extensionItem.attachments, !providers.isEmpty else {
            finish(with: "لم يتم استلام ملف.")
            return
        }

        let group = DispatchGroup()
        var copiedCount = 0
        let lock = NSLock()

        for provider in providers where provider.hasItemConformingToTypeIdentifier(UTType.audio.identifier) {
            group.enter()
            provider.loadFileRepresentation(forTypeIdentifier: UTType.audio.identifier) { [weak self] url, error in
                defer { group.leave() }
                guard let self, let url, error == nil else { return }
                guard let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: HEXTransferShareConstants.appGroupIdentifier) else { return }
                let inbox = container.appendingPathComponent("IncomingAudio", isDirectory: true)
                try? FileManager.default.createDirectory(at: inbox, withIntermediateDirectories: true)
                let destination = inbox.appendingPathComponent("\(UUID().uuidString)-\(url.lastPathComponent)")
                if (try? FileManager.default.copyItem(at: url, to: destination)) != nil {
                    lock.lock(); copiedCount += 1; lock.unlock()
                }
            }
        }

        group.notify(queue: .main) { [weak self] in
            lock.lock()
            let count = copiedCount
            lock.unlock()
            self?.finish(with: count > 0 ? "تمت إضافة الملف إلى HEX TRANSFER." : "تعذر استيراد الملف الصوتي.")
        }
    }

    private func finish(with message: String) {
        let alert = UIAlertController(title: "HEX AUDIO PLAYER", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "حسناً", style: .default) { [weak self] _ in
            self?.extensionContext?.completeRequest(returningItems: nil)
        })
        present(alert, animated: true)
    }
}

private enum HEXTransferShareConstants {
    static let appGroupIdentifier = "group.com.y785.hextransfer"
}
