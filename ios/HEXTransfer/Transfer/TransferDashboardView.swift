import SwiftUI
import UniformTypeIdentifiers

@MainActor
public final class TransferDashboardModel: ObservableObject {
    @Published public var host = ""
    @Published public var port = "8765"
    @Published public var token = ""
    @Published public private(set) var files: [RemoteFile] = []
    @Published public private(set) var status = "غير متصل"
    @Published public var errorMessage: String?

    public let client: HEXTransferClient

    public init(client: HEXTransferClient) { self.client = client }

    public func connect() async {
        guard let portNumber = Int(port) else { errorMessage = "المنفذ غير صالح"; return }
        do {
            try await client.connect(HEXTransferConnection(host: host, port: portNumber, token: token))
            status = "متصل"
            try await refresh()
        } catch {
            status = "فشل الاتصال"
            errorMessage = error.localizedDescription
        }
    }

    public func refresh() async throws {
        files = try await client.listSharedFiles()
    }

    public func upload(urls: [URL]) async {
        for url in urls {
            do { try await client.upload(fileURL: url) }
            catch { errorMessage = error.localizedDescription }
        }
    }

    public func download(_ file: RemoteFile) async {
        let destination = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent(file.name)
        do { try await client.download(file, to: destination); try await refresh() }
        catch { errorMessage = error.localizedDescription }
    }
}

public struct TransferDashboardView: View {
    @StateObject private var model: TransferDashboardModel
    @State private var showingImporter = false

    public init(client: HEXTransferClient) {
        _model = StateObject(wrappedValue: TransferDashboardModel(client: client))
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section("الاتصال") {
                    TextField("IP أو اسم الجهاز", text: $model.host)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("المنفذ", text: $model.port)
                        .keyboardType(.numberPad)
                    SecureField("Token", text: $model.token)
                    HStack {
                        Text(model.status)
                        Spacer()
                        Button("اتصال") { Task { await model.connect() } }
                    }
                }
                Section("الملفات المشتركة") {
                    if model.files.isEmpty {
                        Text("لا توجد ملفات أو لم يتم الاتصال بعد.").foregroundStyle(.secondary)
                    } else {
                        ForEach(model.files) { file in
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(file.name).lineLimit(1)
                                    Text(byteCount(file.size)).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button("تنزيل") { Task { await model.download(file) } }
                            }
                        }
                    }
                    Button("إرسال ملفات إلى Windows") { showingImporter = true }
                }
            }
            .navigationTitle("نقل الملفات")
            .fileImporter(isPresented: $showingImporter, allowedContentTypes: [.item], allowsMultipleSelection: true) { result in
                if case let .success(urls) = result { Task { await model.upload(urls: urls) } }
            }
            .alert("خطأ", isPresented: Binding(get: { model.errorMessage != nil }, set: { if !$0 { model.errorMessage = nil } })) {
                Button("حسناً", role: .cancel) { model.errorMessage = nil }
            } message: { Text(model.errorMessage ?? "") }
        }
    }
}

private func byteCount(_ size: Int64) -> String {
    ByteCountFormatter.string(fromByteCount: size, countStyle: .file)
}
