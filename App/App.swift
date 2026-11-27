import SwiftUI
import UIKit
import UniformTypeIdentifiers
import Security
import AppIntents

@main struct ViePNApp: App {
    @StateObject private var store = FlowStore()
    var body: some Scene { WindowGroup { Home().environmentObject(store).preferredColorScheme(.dark) } }
}

@MainActor final class FlowStore: ObservableObject {
    @Published var flows: [Workflow] = []
    @Published var error = ""
    @Published var pendingPlugin: PluginPackage?
    func preparePlugin(_ data: Data) throws { pendingPlugin = try PluginPackage.decode(data) }
    func install(_ package: PluginPackage) throws {
        let updated = try package.install(into: flows)
        try JSONEncoder().encode(updated).write(to: Self.file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        flows = updated
    }
    static var file: URL { URL.documentsDirectory.appendingPathComponent("workflows.json") }
    init() {
        if FileManager.default.fileExists(atPath: Self.file.path) {
            do { flows = try JSONDecoder().decode([Workflow].self, from: Data(contentsOf: Self.file)); for flow in flows { try flow.validate() } } catch { flows = []; self.error = "Không đọc được thư viện: \(error.localizedDescription)" }
        } else { flows = Templates.all; persist() }
    }
    func persist() { do { try JSONEncoder().encode(flows).write(to: Self.file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication]) } catch { self.error = error.localizedDescription } }
    func save(_ flow: Workflow) { do { try flow.validate(); if let index = flows.firstIndex(where: {$0.id == flow.id}) { flows[index] = flow } else { flows.insert(flow, at: 0) }; persist() } catch { self.error = error.localizedDescription } }
    func remove(_ id: UUID) { flows.removeAll {$0.id == id}; persist() }
}

enum Vault {
    static func query(_ endpoint: String) -> [String: Any] { [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "ViePNShortcutsAI", kSecAttrAccount as String: endpoint] }
    static func read(_ endpoint: String) -> String { var q = query(endpoint); q[kSecReturnData as String] = true; q[kSecMatchLimit as String] = kSecMatchLimitOne; var result: CFTypeRef?; guard SecItemCopyMatching(q as CFDictionary, &result) == errSecSuccess, let data = result as? Data else { return "" }; return String(decoding: data, as: UTF8.self) }
    static func save(_ key: String, endpoint: String) -> Bool { let query = query(endpoint); if key.isEmpty { let status = SecItemDelete(query as CFDictionary); return status == errSecSuccess || status == errSecItemNotFound }; let data = Data(key.utf8); let status = SecItemUpdate(query as CFDictionary, [kSecValueData as String: data] as CFDictionary); if status == errSecSuccess { return true }; guard status == errSecItemNotFound else { return false }; var q = query; q[kSecValueData as String] = data; q[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly; return SecItemAdd(q as CFDictionary, nil) == errSecSuccess }
}
final class NoRedirect: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) { completionHandler(nil) }
}
enum Network {
    static func request(_ req: URLRequest, limit: Int = 1_000_000) async throws -> Data {
        let session = URLSession(configuration: .ephemeral, delegate: NoRedirect(), delegateQueue: nil); defer { session.finishTasksAndInvalidate() }
        let (bytes, response) = try await session.bytes(for: req)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else { throw FlowError.invalid("HTTP \((response as? HTTPURLResponse)?.statusCode ?? 0)") }
        var data = Data(); for try await byte in bytes { guard data.count < limit else { throw FlowError.tooLarge }; data.append(byte) }; return data
    }
}
struct AIService {
    struct Response: Decodable { struct Choice: Decodable { struct Message: Decodable { let content: String? }; let message: Message }; let choices: [Choice] }
    static func generate(prompt: String, endpoint: String, model: String, key: String) async throws -> Workflow {
        guard !key.isEmpty, !model.isEmpty else { throw FlowError.invalid("Hãy cấu hình API key và model trong Cài đặt.") }
        var req = URLRequest(url: try Engine.safeURL(endpoint), timeoutInterval: 60); req.httpMethod = "POST"; req.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization"); req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: ["model": model, "messages": [["role":"system", "content":AIParser.instruction], ["role":"user", "content":prompt]]])
        let response = try JSONDecoder().decode(Response.self, from: await Network.request(req, limit: 300_000)); guard let raw = response.choices.first?.message.content else { throw FlowError.invalid("AI không trả nội dung.") }
        if let obj = try? JSONSerialization.jsonObject(with: Data(raw.utf8)) as? [String: Any], let reason = obj["error"] as? String { throw FlowError.invalid(reason) }; return try AIParser.parse(raw)
    }
}

extension UTType { static let viepnPlugin = UTType(exportedAs: "com.viepn.automation.plugin", conformingTo: .json) }
struct PluginDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.viepnPlugin] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws { guard let data = configuration.file.regularFileContents else { throw FlowError.invalid("Không đọc được file.") }; _ = try PluginPackage.decode(data); self.data = data }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}
func readImport(_ url: URL) throws -> Data {
    let access = url.startAccessingSecurityScopedResource(); defer { if access { url.stopAccessingSecurityScopedResource() } }
    if let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size > PluginPackage.maximumBytes { throw FlowError.tooLarge }
    let data = try Data(contentsOf: url); guard data.count <= PluginPackage.maximumBytes else { throw FlowError.tooLarge }; return data
}
struct PluginReview: View {
    @EnvironmentObject var store: FlowStore
    @Environment(\.dismiss) private var dismiss
    let package: PluginPackage
    @State private var error = ""
    var existing: Workflow? { store.flows.first { $0.plugin?.id == package.pluginID || $0.id == package.pluginID } }
    var body: some View { NavigationStack { List {
        Section("Thông tin plugin") { Text(package.workflow.name).font(.title2.bold()); Text(package.workflow.summary); LabeledContent("Phiên bản", value: String(package.revision)); LabeledContent("Tác giả (tự khai)", value: package.author.isEmpty ? "Không rõ" : package.author); Text("Nguồn chưa được xác minh. File không tự chạy khi cài.").foregroundStyle(.secondary) }
        Section("Quyền khi thực thi") { if package.permissions.isEmpty { Text("Không có hành động cần xác nhận.") }; ForEach(package.permissions, id: \.self) { Label($0.title, systemImage: "lock.shield") }; Text("Quyền được xác định từ các bước thực tế; cài plugin không cấp quyền tự động.").font(.caption) }
        Section("Toàn bộ hành động") { ForEach(package.workflow.steps) { step in VStack(alignment: .leading) { Text(step.action.title).font(.headline); if !step.value.isEmpty { Text(step.value).textSelection(.enabled) }; if !step.extra.isEmpty { Text(step.extra).textSelection(.enabled) } } } }
        if let existing { Section("Cập nhật") { Text("Thay thế ‘\(existing.name)’ và các chỉnh sửa cục bộ. Phiên bản hiện tại: \(existing.plugin?.revision ?? 1).") } }
        if !error.isEmpty { Section("Lỗi") { Text(error).foregroundStyle(.orange) } }
        Section { Button(existing == nil ? "Cài plugin" : "Xác nhận thay thế plugin") { do { try store.install(package); dismiss() } catch { self.error = error.localizedDescription } }.disabled((existing?.plugin?.revision ?? 0) > package.revision) }
    }.navigationTitle("Xem trước plugin").toolbar { ToolbarItem(placement: .cancellationAction) { Button("Hủy") { dismiss() } } } } }
}
private let accent = Color(red: 0.43, green: 0.82, blue: 0.96)
struct Home: View {
    @EnvironmentObject var store: FlowStore
    @State private var selection = 0
    var body: some View {
        TabView(selection: $selection) {
            NavigationStack { LibraryView() }.tabItem { Label("Thư viện", systemImage: "square.stack.3d.up") }.tag(0)
            NavigationStack { AIView() }.tabItem { Label("AI Studio", systemImage: "sparkles") }.tag(1)
            NavigationStack { SettingsView() }.tabItem { Label("Cài đặt", systemImage: "gearshape") }.tag(2)
        }.tint(accent)
        .sheet(item: $store.pendingPlugin) { PluginReview(package: $0).environmentObject(store) }
        .onOpenURL { url in do { selection = 0; try store.preparePlugin(readImport(url)) } catch { store.error = error.localizedDescription } }
        .alert("Thông báo", isPresented: Binding(get: {!store.error.isEmpty}, set: {if !$0 {store.error = ""}})) { Button("OK") {store.error = ""} } message: {Text(store.error)}
    }
}
struct LibraryView: View {
    @EnvironmentObject var store: FlowStore
    @State private var editing: Workflow?
    @State private var running: Workflow?
    @State private var search = ""
    @State private var importing = false
    @State private var deleting: Workflow?
    @State private var exporting = false
    @State private var exportDocument: PluginDocument?
    @State private var exportName = "ViePN-Plugin"
    var filtered: [Workflow] { store.flows.filter { search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) } }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 10) { Label("VIEPN / AUTOMATION", systemImage: "bolt.horizontal.circle").font(.caption.monospaced()).foregroundStyle(accent); Text("Mọi việc,\nmột chạm.").font(.system(size: 38, weight: .bold, design: .rounded)); Text("\(store.flows.count) quy trình trong thư viện").foregroundStyle(.secondary) }.frame(maxWidth: .infinity, alignment: .leading).padding(24).background(.linearGradient(colors: [Color.blue.opacity(0.28), Color.indigo.opacity(0.10)], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 28))
                Button { importing = true } label: { Label("Thêm plugin từ file", systemImage: "shippingbox.and.arrow.backward").frame(maxWidth: .infinity) }.buttonStyle(.bordered)
                TextField("Tìm phím tắt", text: $search).textFieldStyle(.roundedBorder)
                ForEach(filtered) { flow in
                    VStack(alignment: .leading, spacing: 12) {
                        HStack { Image(systemName: "bolt.fill").foregroundStyle(accent).frame(width: 38, height: 38).background(accent.opacity(0.13), in: RoundedRectangle(cornerRadius: 12)); VStack(alignment: .leading) { Text(flow.name).font(.headline); Text("\(flow.steps.count) hành động" + (flow.plugin.map { " · Plugin v\($0.revision)" } ?? "")).font(.caption).foregroundStyle(.secondary) }; Spacer(); Menu { Button("Chỉnh sửa", systemImage: "pencil") {editing = flow}; Button("Xuất plugin", systemImage: "shippingbox") { do { exportDocument = PluginDocument(data: try PluginPackage(workflow: flow).encode()); exportName = flow.name.replacingOccurrences(of: "/", with: "-"); exporting = true } catch { store.error = error.localizedDescription } }; if let data = try? JSONEncoder().encode(flow), let str = String(data: data, encoding: .utf8) { ShareLink(item: str) { Label("Chia sẻ JSON", systemImage: "square.and.arrow.up") } }; Button("Xóa", systemImage: "trash", role: .destructive) {deleting = flow} } label: {Image(systemName: "ellipsis.circle").font(.title2)} }
                        Text(flow.summary).font(.subheadline).foregroundStyle(.secondary)
                        Button {running = flow} label: {Label("Chạy phím tắt", systemImage: "play.fill").frame(maxWidth: .infinity)}.buttonStyle(.borderedProminent).tint(accent).foregroundStyle(.black)
                    }.padding(16).background(.thinMaterial, in: RoundedRectangle(cornerRadius: 20))
                }
            }.padding()
        }.navigationTitle("Phím tắt").toolbar { ToolbarItemGroup(placement: .topBarTrailing) { Button {importing = true} label: {Image(systemName: "square.and.arrow.down")}; Button {editing = Workflow(name: "Phím tắt mới", steps: [.init(action: .text)])} label: {Image(systemName: "plus.circle.fill")} } }
        .sheet(item: $editing) { EditorView(flow: $0) {store.save($0)} }
        .sheet(item: $running) { RunnerView(flow: $0) }
        .confirmationDialog("Xóa phím tắt?", isPresented: Binding(get: {deleting != nil}, set: {if !$0 {deleting = nil}}), titleVisibility: .visible) { Button("Xóa", role: .destructive) {if let flow = deleting {store.remove(flow.id)}; deleting = nil} }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.viepnPlugin, .json, .plainText]) { result in do {
            let url = try result.get(); let data = try readImport(url)
            if url.pathExtension.lowercased() == "viepnplugin" || ((try? JSONSerialization.jsonObject(with: data)) as? [String: Any])?["format"] != nil { try store.preparePlugin(data) }
            else { editing = try AIParser.parse(String(decoding: data, as: UTF8.self)) }
        } catch { store.error = error.localizedDescription } }
        .fileExporter(isPresented: $exporting, document: exportDocument, contentType: .viepnPlugin, defaultFilename: exportName) { result in if case .failure(let error) = result { store.error = error.localizedDescription } }
    }
}
struct EditorView: View {
    @Environment(\.dismiss) private var dismiss
    @State var flow: Workflow
    var onSave: (Workflow) -> Void
    @State private var error = ""
    var body: some View {
        NavigationStack { List {
            Section("Thông tin") { TextField("Tên", text: $flow.name); TextField("Mô tả", text: $flow.summary, axis: .vertical) }
            Section("Luồng hành động · kéo để sắp xếp") {
                ForEach($flow.steps) { $step in
                    VStack(alignment: .leading, spacing: 10) { Label(step.action.title, systemImage: step.action.needsApproval ? "lock.shield" : "bolt.circle").font(.headline).foregroundStyle(accent); Picker("Hành động", selection: $step.action) {ForEach(Action.allCases, id: \.self) { Text($0.title).tag($0) }}; if let label = step.action.parameterLabel {TextField(label, text: $step.value, axis: .vertical)}; if step.action == .replace {TextField("Thay bằng", text: $step.extra)} }
                }.onDelete {flow.steps.remove(atOffsets: $0)}.onMove {flow.steps.move(fromOffsets: $0, toOffset: $1)}
                Menu {ForEach(Action.allCases, id: \.self) { action in Button(action.title) {flow.steps.append(.init(action: action))}}} label: {Label("Thêm hành động", systemImage: "plus.circle.fill")}.disabled(flow.steps.count >= 50)
            }
            Section {Text("Dùng {{input}} để chèn đầu ra của bước trước vào tham số. Hành động có biểu tượng khóa cần xác nhận khi chạy.").font(.caption).foregroundStyle(.secondary)}
        }.navigationTitle("Workflow Studio").toolbar { ToolbarItem(placement: .cancellationAction) {Button("Hủy") {dismiss()}}; ToolbarItem(placement: .primaryAction) {Button("Lưu") {do {try flow.validate(); onSave(flow); dismiss()} catch {self.error = error.localizedDescription}}}; ToolbarItem(placement: .bottomBar) {EditButton()} }
        .alert("Kiểm tra phím tắt", isPresented: Binding(get: {!error.isEmpty}, set: {if !$0 {error = ""}})) {Button("OK") {error = ""}} message: {Text(error)} }
    }
}
struct AIView: View {
    @EnvironmentObject var store: FlowStore
    @AppStorage("endpoint") private var endpoint = "https://api.openai.com/v1/chat/completions"
    @AppStorage("model") private var model = "gpt-4.1-mini"
    @State private var prompt = ""
    @State private var busy = false
    @State private var draft: Workflow?
    @State private var error = ""
    var body: some View {
        ScrollView { VStack(alignment: .leading, spacing: 18) {
            Image(systemName: "sparkles").font(.system(size: 48)).foregroundStyle(accent)
            Text("Bạn muốn tự động hóa điều gì?").font(.largeTitle.bold())
            Text("AI tạo một quy trình có thể chỉnh sửa. Không hành động nào được chạy tự động khi tạo.").foregroundStyle(.secondary)
            TextField("Mô tả bằng tiếng Việt…", text: $prompt, axis: .vertical).lineLimit(5...10).padding().background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
            ForEach(["Xóa khoảng trắng, viết hoa và sao chép kết quả", "Đếm số ký tự của nội dung nhập", "Tạo ngày giờ hiện tại rồi sao chép"], id: \.self) { example in Button {prompt = example} label: {Label(example, systemImage: "wand.and.stars").frame(maxWidth: .infinity, alignment: .leading)}.buttonStyle(.bordered) }
            Button {generate()} label: {HStack {if busy {ProgressView()} else {Image(systemName: "sparkles")}; Text(busy ? "Đang tạo…" : "Tạo phím tắt AI")}.frame(maxWidth: .infinity)}.buttonStyle(.borderedProminent).tint(accent).foregroundStyle(.black).disabled(busy || prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || prompt.count > 8000)
            Button { UIPasteboard.general.string = PluginPackage.aiInstruction } label: { Label("Sao chép hướng dẫn tạo plugin cho AI bên ngoài", systemImage: "doc.on.doc") }.buttonStyle(.bordered)
            Text("Dán hướng dẫn vào ChatGPT hoặc AI trên máy tính, thêm yêu cầu của bạn, tải file .viepnplugin rồi nhập vào Thư viện.").font(.caption).foregroundStyle(.secondary)
            Text("Mô tả bạn nhập sẽ được gửi đến nhà cung cấp API đã chọn. Không nhập mật khẩu hoặc thông tin bí mật.").font(.caption).foregroundStyle(.secondary)
            if !error.isEmpty {Text(error).foregroundStyle(.orange)}
        }.padding(24) }.navigationTitle("AI Studio").sheet(item: $draft) {EditorView(flow: $0) {store.save($0)}}
    }
    func generate() {busy = true; error = ""; Task {defer {busy = false}; do {draft = try await AIService.generate(prompt: prompt, endpoint: endpoint, model: model, key: Vault.read(endpoint))} catch {self.error = error.localizedDescription}}}
}
struct SettingsView: View {
    @AppStorage("endpoint") private var endpoint = "https://api.openai.com/v1/chat/completions"
    @AppStorage("model") private var model = "gpt-4.1-mini"
    @State private var key = ""
    @State private var message = ""
    var body: some View {Form {
        Section {
            Button("OpenAI") {endpoint = "https://api.openai.com/v1/chat/completions"; model = "gpt-4.1-mini"}
            Button("Gemini (OpenAI-compatible)") {endpoint = "https://generativelanguage.googleapis.com/v1beta/openai/chat/completions"; model = "gemini-2.5-flash"}
            TextField("Endpoint HTTPS", text: $endpoint).textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL)
            TextField("Model", text: $model).textInputAutocapitalization(.never).autocorrectionDisabled()
            SecureField("API key", text: $key).textInputAutocapitalization(.never).autocorrectionDisabled()
            Button("Lưu API key vào Keychain") {message = Vault.save(key, endpoint: endpoint) ? "Đã lưu." : "Không thể lưu Keychain."}
            if !message.isEmpty {Text(message).font(.caption)}
        } header: {Text("AI Provider")} footer: {Text("Chỉ sử dụng endpoint tin cậy: API key và prompt sẽ được gửi tới URL này. API có thể phát sinh phí riêng. Đổi model nếu nhà cung cấp ngừng hỗ trợ model mặc định.")}
        Section("Tích hợp iOS") {ShortcutsLink(); Text("Trong Apple Phím tắt, thêm hành động Mở ViePN Shortcuts AI. Hành động Chạy workflow ViePN chạy quy trình chỉ xử lý dữ liệu; quy trình cần clipboard hoặc mạng phải mở app để xác nhận.").font(.caption)}
        Section("Phiên bản") {Text("ViePN Shortcuts AI · 0.2.0"); Text("Quy trình lưu cục bộ. Không tự động chạy nền.").font(.caption)}
    }.navigationTitle("Cài đặt").onAppear {key = Vault.read(endpoint)}.onChange(of: endpoint) { _, newValue in key = Vault.read(newValue); message = "" } }
}
struct RunnerView: View {
    @Environment(\.dismiss) private var dismiss
    let flow: Workflow
    @State private var input = ""
    @State private var result: RunResult?
    @State private var error = ""
    @State private var running = false
    @State private var task: Task<Void, Never>?
    @State private var approval = false
    @State private var approvalText = ""
    @State private var decision: CheckedContinuation<Bool, Never>?
    var body: some View {NavigationStack {Form {
        Section("Đầu vào") {TextField("Văn bản hoặc URL", text: $input, axis: .vertical).lineLimit(3...8)}
        Section("Các bước") {ForEach(flow.steps) {step in Label(step.action.title, systemImage: step.action.needsApproval ? "lock.shield" : "checkmark.circle")}}
        Section {Button(running ? "Đang chạy…" : "Chạy ngay") {start()}.disabled(running); if running {Button("Dừng", role: .cancel) {stop()}}}
        if let result {Section("Kết quả") {Text(result.output).textSelection(.enabled); ShareLink(item: result.output); ForEach(result.trace) {trace in HStack {Text(trace.action.title); Spacer(); Text("\(trace.size) B").foregroundStyle(.secondary)}}}}
        if !error.isEmpty {Section("Lỗi") {Text(error).foregroundStyle(.orange)}}
    }.navigationTitle(flow.name).toolbar {ToolbarItem(placement: .cancellationAction) {Button("Đóng") {stop(); dismiss()}}}
    .alert("Cho phép hành động?", isPresented: $approval) {Button("Cho phép") {resolve(true)}; Button("Từ chối", role: .cancel) {resolve(false)}} message: {Text(approvalText)}
    .onDisappear {stop()}}
    }
    @MainActor func resolve(_ value: Bool) {let pending = decision; decision = nil; approval = false; pending?.resume(returning: value)}
    @MainActor func stop() {task?.cancel(); resolve(false)}
    @MainActor func confirm(_ message: String) async -> Bool {if Task.isCancelled {return false}; return await withCheckedContinuation {continuation in decision = continuation; approvalText = message; approval = true}}
    @MainActor func start() {running = true; error = ""; result = nil; task = Task {defer {running = false}; do {result = try await Engine().run(flow, input: input) { action, value, current in
        let detail = [.openURL, .httpGet].contains(action) ? "\n\(value)" : ""
        guard await confirm(action.title + detail) else {throw FlowError.denied}; try Task.checkCancellation()
        switch action {
        case .clipboardRead: return UIPasteboard.general.string ?? ""
        case .clipboardWrite: UIPasteboard.general.string = current; return current
        case .openURL: let url = try Engine.safeURL(value); guard await UIApplication.shared.open(url) else {throw FlowError.invalid("Không mở được URL.")}; return current
        case .httpGet: let data = try await Network.request(URLRequest(url: try Engine.safeURL(value), timeoutInterval: 25)); guard let text = String(data: data, encoding: .utf8) else {throw FlowError.invalid("Phản hồi không phải UTF-8.")}; return text
        default: throw FlowError.unsupported
        }
    }} catch {self.error = error.localizedDescription}}}
}
struct OpenViePNIntent: AppIntent {
    static var title: LocalizedStringResource = "Mở ViePN Shortcuts AI"
    static var openAppWhenRun: Bool = true
    @MainActor func perform() async throws -> some IntentResult { .result() }
}
struct RunViePNIntent: AppIntent {
    static var title: LocalizedStringResource = "Chạy workflow ViePN"
    static var description = IntentDescription("Chạy quy trình xử lý dữ liệu đã lưu, không có hành động cần xác nhận.")
    @Parameter(title: "Tên workflow") var workflowName: String
    @Parameter(title: "Đầu vào") var input: String
    @MainActor func perform() async throws -> some IntentResult & ReturnsValue<String> {
        let flows = try JSONDecoder().decode([Workflow].self, from: Data(contentsOf: FlowStore.file))
        let matches = flows.filter { $0.name == workflowName }
        guard matches.count == 1, let flow = matches.first else { throw FlowError.invalid("Không tìm thấy một workflow duy nhất có tên này.") }
        guard !flow.steps.contains(where: { $0.action.needsApproval }) else { throw FlowError.denied }
        let result = try await Engine().run(flow, input: input) { _,_,_ in throw FlowError.denied }
        return .result(value: result.output)
    }
}
struct ViePNAppShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] { AppShortcut(intent: OpenViePNIntent(), phrases: ["Open \(.applicationName)"], shortTitle: "Mở ViePN", systemImageName: "bolt.circle") }
}
