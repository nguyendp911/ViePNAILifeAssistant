import SwiftUI
import Combine
import UIKit
import UniformTypeIdentifiers
import Security
import AppIntents
import Vision
import ImageIO
import AVFoundation
import PhotosUI

@main struct ViePNApp: App {
    @UIApplicationDelegateAdaptor(ViePNLauncherDelegate.self) private var launcherDelegate
    @StateObject private var store = FlowStore()
    var body: some Scene { WindowGroup { Home().environmentObject(store).preferredColorScheme(.dark) } }
}

@MainActor final class FlowStore: ObservableObject {
    @Published var flows: [Workflow] = []
    @Published var error = ""
    @Published var pendingPlugin: PluginPackage?
    @Published var launchFlow: Workflow?
    @Published var quickPins: [UUID] = LauncherPins.load()
    func toggleQuickPin(_ id: UUID) { if quickPins.contains(id) { quickPins.removeAll { $0 == id } } else { quickPins.insert(id, at: 0); quickPins = Array(quickPins.prefix(4)) }; LauncherPins.save(quickPins); refreshQuickActions() }
    func refreshQuickActions() { LauncherPins.publish(quickPins, flows: flows) }
    func openWorkflow(_ id: UUID) { do { launchFlow = try WorkflowLaunchLink.resolve(id, in: flows) } catch { self.error = error.localizedDescription } }
    func preparePlugin(_ data: Data) throws { pendingPlugin = try PluginPackage.decode(data) }
    func install(_ package: PluginPackage) throws {
        let updated = try package.install(into: flows)
        try JSONEncoder().encode(updated).write(to: Self.file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        flows = updated; refreshQuickActions()
    }
    static var file: URL { URL.documentsDirectory.appendingPathComponent("workflows.json") }
    init() {
        if FileManager.default.fileExists(atPath: Self.file.path) {
            do { flows = try JSONDecoder().decode([Workflow].self, from: Data(contentsOf: Self.file)); for flow in flows { try flow.validate() } } catch { flows = []; self.error = "Không đọc được thư viện: \(error.localizedDescription)" }
        } else { flows = Templates.all; persist() }
    }
    func persist() { do { try JSONEncoder().encode(flows).write(to: Self.file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication]) } catch { self.error = error.localizedDescription } }
    func save(_ flow: Workflow) { do { try flow.validate(); if let index = flows.firstIndex(where: {$0.id == flow.id}) { flows[index] = flow } else { flows.insert(flow, at: 0) }; persist() } catch { self.error = error.localizedDescription } }
    func remove(_ id: UUID) { do { let updated = flows.filter { $0.id != id }; try JSONEncoder().encode(updated).write(to: Self.file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication]); flows = updated; try LocalPluginData.erase(id) } catch { self.error = "Không thể hoàn tất xóa: " + error.localizedDescription } }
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
        if let appearance = package.workflow.appearance { Section("Mini App") { MiniAppHero(name: package.workflow.name, appearance: appearance); if let dashboard = appearance.dashboard { LabeledContent("Bộ sưu tập", value: dashboard.collection) } } }
        if let form = package.workflow.form { Section("Giao diện plugin") { Text(form.title); ForEach(form.fields) { field in LabeledContent(field.label, value: field.kind.rawValue) } } }
        Section("Quyền khi thực thi") { if package.permissions.isEmpty { Text("Không có hành động cần xác nhận.") }; ForEach(package.permissions, id: \.self) { Label($0.title, systemImage: "lock.shield") }; Text("Quyền được xác định từ các bước thực tế; cài plugin không cấp quyền tự động.").font(.caption) }
        Section("Toàn bộ hành động") { ForEach(package.workflow.steps) { step in VStack(alignment: .leading) { Text(step.action.title).font(.headline); if !step.value.isEmpty { Text(step.value).textSelection(.enabled) }; if !step.extra.isEmpty { Text(step.extra).textSelection(.enabled) } } } }
        if let existing { Section("Cập nhật") { Text("Thay thế ‘\(existing.name)’ và các chỉnh sửa cục bộ. Dữ liệu đã lưu của plugin được giữ; phiên bản mới có thể đọc dữ liệu đó khi bạn cho phép. Phiên bản hiện tại: \(existing.plugin?.revision ?? 1).") } }
        if !error.isEmpty { Section("Lỗi") { Text(error).foregroundStyle(.orange) } }
        Section { Button(existing == nil ? "Cài plugin" : "Xác nhận thay thế plugin") { do { try store.install(package); dismiss() } catch { self.error = error.localizedDescription } }.disabled((existing?.plugin?.revision ?? 0) > package.revision) }
    }.navigationTitle("Xem trước plugin").toolbar { ToolbarItem(placement: .cancellationAction) { Button("Hủy") { dismiss() } } } } }
}
private let accent = Color(red: 0.43, green: 0.82, blue: 0.96)
struct Home: View {
    @EnvironmentObject var store: FlowStore
    @State private var selection = 0
    @Environment(\.scenePhase) private var scenePhase
    var body: some View {
        TabView(selection: $selection) {
            NavigationStack { LibraryView() }.tabItem { Label("Thư viện", systemImage: "square.stack.3d.up") }.tag(0)
            NavigationStack { AIView() }.tabItem { Label("AI Studio", systemImage: "sparkles") }.tag(1)
            NavigationStack { PluginGallery() }.tabItem { Label("Khám phá", systemImage: "square.grid.2x2") }.tag(3)
            NavigationStack { SettingsView() }.tabItem { Label("Cài đặt", systemImage: "gearshape") }.tag(2)
        }.tint(accent)
        .onAppear { store.refreshQuickActions() }
        .onChange(of: store.flows) { _, _ in store.refreshQuickActions() }
        .onChange(of: store.quickPins) { _, _ in store.refreshQuickActions() }
        .sheet(item: $store.pendingPlugin) { PluginReview(package: $0).environmentObject(store) }
        .fullScreenCover(item: $store.launchFlow) { RunnerView(flow: $0) }
        .onOpenURL { url in
            selection = 0
            do {
                if url.scheme?.lowercased() == WorkflowLaunchLink.scheme {
                    store.openWorkflow(try WorkflowLaunchLink.identifier(from: url))
                } else if url.isFileURL {
                    try store.preparePlugin(readImport(url))
                } else { throw FlowError.invalid("Liên kết không được hỗ trợ.") }
            } catch { store.error = error.localizedDescription }
        }
        .onAppear { consumeShortcutRequest() }
        .onChange(of: scenePhase) { _, phase in if phase == .active { consumeShortcutRequest() } }
        .onReceive(NotificationCenter.default.publisher(for: ShortcutLaunchRequest.notification)) { _ in consumeShortcutRequest() }
        .alert("Thông báo", isPresented: Binding(get: {!store.error.isEmpty}, set: {if !$0 {store.error = ""}})) { Button("OK") {store.error = ""} } message: {Text(store.error)}
    }
    private func consumeShortcutRequest() {
        guard let id = ShortcutLaunchRequest.consume() else { return }
        selection = 0; store.openWorkflow(id)
    }
}
struct LibraryView: View {
    @EnvironmentObject var store: FlowStore
    @State private var editing: Workflow?
    @State private var homeSetup: Workflow?
    @State private var batchSetup = false
    @State private var search = ""
    @State private var importing = false
    @State private var deleting: Workflow?
    @State private var exporting = false
    @State private var exportDocument: PluginDocument?
    @State private var exportName = "ViePN-Plugin"
    @State private var urlImport = false
    var filtered: [Workflow] { store.flows.filter { search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) } }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 10) { Label("VIEPN / AUTOMATION", systemImage: "bolt.horizontal.circle").font(.caption.monospaced()).foregroundStyle(accent); Text("Mọi việc,\nmột chạm.").font(.system(size: 38, weight: .bold, design: .rounded)); Text("\(store.flows.count) quy trình trong thư viện").foregroundStyle(.secondary) }.frame(maxWidth: .infinity, alignment: .leading).padding(24).background(.linearGradient(colors: [Color.blue.opacity(0.28), Color.indigo.opacity(0.10)], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 28))
                Button { importing = true } label: { Label("Thêm plugin từ file", systemImage: "shippingbox.and.arrow.backward").frame(maxWidth: .infinity) }.buttonStyle(.bordered)
                Button { urlImport = true } label: { Label("Nhập plugin từ URL HTTPS", systemImage: "link").frame(maxWidth: .infinity) }.buttonStyle(.bordered)
                Button { batchSetup = true } label: { Label("Home Screen Studio · nhiều biểu tượng", systemImage: "square.grid.2x2").frame(maxWidth: .infinity) }.buttonStyle(.bordered)
                TextField("Tìm phím tắt", text: $search).textFieldStyle(.roundedBorder)
                ForEach(filtered) { flow in
                    VStack(alignment: .leading, spacing: 12) {
                        HStack { Image(systemName: flow.appearance?.icon.symbol ?? "bolt.fill").foregroundStyle(flow.appearance?.theme.tint ?? accent).frame(width: 38, height: 38).background((flow.appearance?.theme.tint ?? accent).opacity(0.13), in: RoundedRectangle(cornerRadius: 12)); VStack(alignment: .leading) { Text(flow.name).font(.headline); Text("\(flow.steps.count) hành động" + (flow.plugin.map { " · Plugin v\($0.revision)" } ?? "")).font(.caption).foregroundStyle(.secondary) }; Spacer(); Menu { Button("Đưa ra màn hình chính", systemImage: "plus.app") { homeSetup = flow }; Button(store.quickPins.contains(flow.id) ? "Bỏ ghim mở nhanh" : "Ghim mở nhanh", systemImage: "pin") { store.toggleQuickPin(flow.id) }; Button("Chỉnh sửa", systemImage: "pencil") {editing = flow}; Button("Nhân bản", systemImage: "plus.square.on.square") { var copy = flow; copy.id = UUID(); copy.plugin = nil; copy.name = String((flow.name + " - Bản sao").prefix(120)); store.save(copy) }; Button("Xuất plugin", systemImage: "shippingbox") { do { exportDocument = PluginDocument(data: try PluginPackage(workflow: flow).encode()); exportName = flow.name.replacingOccurrences(of: "/", with: "-"); exporting = true } catch { store.error = error.localizedDescription } }; if let data = try? JSONEncoder().encode(flow), let str = String(data: data, encoding: .utf8) { ShareLink(item: str) { Label("Chia sẻ JSON", systemImage: "square.and.arrow.up") } }; Button("Xóa", systemImage: "trash", role: .destructive) {deleting = flow} } label: {Image(systemName: "ellipsis.circle").font(.title2)} }
                        Text(flow.summary).font(.subheadline).foregroundStyle(.secondary)
                        Button {store.openWorkflow(flow.id)} label: {Label("Chạy phím tắt", systemImage: "play.fill").frame(maxWidth: .infinity)}.buttonStyle(.borderedProminent).tint(accent).foregroundStyle(.black)
                    }.padding(16).background(.thinMaterial, in: RoundedRectangle(cornerRadius: 20))
                }
            }.padding()
        }.navigationTitle("Phím tắt").toolbar { ToolbarItemGroup(placement: .topBarTrailing) { Button {importing = true} label: {Image(systemName: "square.and.arrow.down")}; Button {editing = Workflow(name: "Phím tắt mới", steps: [.init(action: .text)])} label: {Image(systemName: "plus.circle.fill")} } }
        .sheet(item: $editing) { EditorView(flow: $0) {store.save($0)} }
        .sheet(isPresented: $urlImport) { URLPluginView { data in urlImport = false; DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { do { try store.preparePlugin(data) } catch { store.error = error.localizedDescription } } } }
        .sheet(item: $homeSetup) { LauncherStudio(flow: $0) }
        .sheet(isPresented: $batchSetup) { LauncherStudio(flow: nil) }
        .confirmationDialog("Xóa phím tắt và dữ liệu riêng của nó?", isPresented: Binding(get: {deleting != nil}, set: {if !$0 {deleting = nil}}), titleVisibility: .visible) { Button("Xóa", role: .destructive) {if let flow = deleting {store.remove(flow.id)}; deleting = nil} }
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
    @State private var showRepair = false
    @State private var optimized: Workflow?
    @State private var showForm = false
    @State private var showAppearance = false
    var body: some View {
        NavigationStack { List {
            Section("Thông tin") { TextField("Tên", text: $flow.name); TextField("Mô tả", text: $flow.summary, axis: .vertical) }
            Section("Luồng hành động · kéo để sắp xếp") {
                ForEach($flow.steps) { $step in
                    VStack(alignment: .leading, spacing: 10) { Label(step.action.title, systemImage: step.action.needsApproval ? "lock.shield" : "bolt.circle").font(.headline).foregroundStyle(accent); Picker("Hành động", selection: $step.action) {ForEach(Action.allCases, id: \.self) { Text($0.title).tag($0) }}; if let label = step.action.parameterLabel {TextField(label, text: $step.value, axis: .vertical)}; if let label = step.action.extraLabel {TextField(label, text: $step.extra)} }
                }.onDelete {flow.steps.remove(atOffsets: $0)}.onMove {flow.steps.move(fromOffsets: $0, toOffset: $1)}
                Menu {ForEach(Action.allCases, id: \.self) { action in Button(action.title) {flow.steps.append(.init(action: action))}}} label: {Label("Thêm hành động", systemImage: "plus.circle.fill")}.disabled(flow.steps.count >= 50)
            }
            Section("Studio Pro") {
                NavigationLink { WorkflowMap(flow: $flow) } label: { Label("Sơ đồ workflow", systemImage: "point.3.connected.trianglepath.dotted") }
                NavigationLink { DiagnosticsView(flow: flow) } label: { Label("Kiểm tra & mô phỏng offline", systemImage: "checkmark.shield") }
                Button { showRepair = true } label: { Label("AI đề xuất sửa workflow", systemImage: "wand.and.stars") }
                Button { showForm = true } label: { Label("Thiết kế biểu mẫu plugin", systemImage: "rectangle.and.pencil.and.ellipsis") }
                Button { showAppearance = true } label: { Label("Mini App Design Studio", systemImage: "paintpalette") }
                Button { do { optimized = try WorkflowOptimizer.proposal(flow) } catch { self.error = error.localizedDescription } } label: { Label("Tối ưu các bước trùng lặp", systemImage: "bolt.badge.checkmark") }
                if let optimized {
                    Text("Đề xuất: \(flow.steps.count) → \(optimized.steps.count) bước").font(.caption)
                    Button("Áp dụng đề xuất") { flow = optimized; self.optimized = nil }
                }
            }
            Section {Text("{{input}} chèn đầu ra trước; {{var:name}} chèn biến đã lưu. Các điều kiện bỏ qua bước khi sai. Biểu tượng khóa yêu cầu xác nhận.").font(.caption).foregroundStyle(.secondary)}
        }.navigationTitle("Workflow Studio").toolbar { ToolbarItem(placement: .cancellationAction) {Button("Hủy") {dismiss()}}; ToolbarItem(placement: .primaryAction) {Button("Lưu") {do {try flow.validate(); onSave(flow); dismiss()} catch {self.error = error.localizedDescription}}}; ToolbarItem(placement: .bottomBar) {EditButton()} }
        .sheet(isPresented: $showRepair) { RepairView(original: flow) { updated in flow = updated } }
        .sheet(isPresented: $showForm) { FormDesigner(form: flow.form) { form in flow.form = form } }
        .sheet(isPresented: $showAppearance) { AppearanceDesigner(name: flow.name, appearance: flow.appearance) { flow.appearance = $0 } }
        .onChange(of: flow.steps) { _, _ in optimized = nil }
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
            Text("Bạn muốn tạo công cụ gì?").font(.largeTitle.bold())
            Text("AI Architect tạo workflow, biểu mẫu, phong cách và dashboard có thể chỉnh sửa. Không tự chạy hoặc cấp quyền khi tạo.").foregroundStyle(.secondary)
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
        Section("Tích hợp iOS") {ShortcutsLink(); Text("Đưa từng plugin ra màn hình chính từ menu của plugin. Hành động Mở plugin ViePN chọn theo ID ổn định; không tự chạy tác vụ.").font(.caption); Text("Trong Apple Phím tắt, thêm hành động Mở ViePN Shortcuts AI. Hành động Chạy workflow ViePN chạy quy trình chỉ xử lý dữ liệu; quy trình cần clipboard hoặc mạng phải mở app để xác nhận.").font(.caption)}
        Section("Smart Notification Automation") { NavigationLink { NotificationSetupView() } label: { Label("Thiết lập thông báo & đọc tiền", systemImage: "bell.badge") } }
        Section("Plugin SDK") { NavigationLink { ActionCatalogView() } label: { Label("Danh mục hành động", systemImage: "books.vertical") }; NavigationLink { SDKExportView() } label: { Label("Xuất bộ hướng dẫn AI & SDK", systemImage: "square.and.arrow.up") } }
        Section("Phiên bản") {Text("ViePN Shortcuts AI · 0.6.1"); Text("Quy trình lưu cục bộ. Không tự động chạy nền.").font(.caption)}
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
    @State private var values: [String: String] = [:]
    @State private var selectedFile: URL?
    @State private var outputFile: URL?
    @State private var selectingFile = false
    @State private var workspace = UUID()
    @State private var speech = AVSpeechSynthesizer()
    @State private var database = PluginDatabase()
    @State private var showData = false
    @AppStorage("endpoint") private var endpoint = "https://api.openai.com/v1/chat/completions"
    @AppStorage("model") private var model = "gpt-4.1-mini"
    var body: some View {NavigationStack {Form {
        if let appearance = flow.appearance { Section { MiniAppHero(name: flow.name, appearance: appearance) }.listRowInsets(EdgeInsets()).listRowBackground(Color.clear) }
        if let dashboard = flow.appearance?.dashboard { Section("Dashboard") { MiniDashboard(database: database, spec: dashboard); Button("Quản lý dữ liệu", systemImage: "tray.full") { showData = true }.disabled(running) } }
        else if flow.steps.contains(where: { $0.action.usesDatabase }) { Section("Dữ liệu plugin") { Button("Quản lý dữ liệu", systemImage: "tray.full") { showData = true }.disabled(running) } }
        if let form = flow.form {
            Section(form.title) {
                ForEach(form.fields) { field in DynamicFieldView(field: field, value: Binding(get: { values[field.key] ?? "" }, set: { values[field.key] = $0 })) }
            }.disabled(running)
        } else {
            Section(flow.steps.contains(where: { $0.action.usesNotification }) ? "Nội dung thông báo thử nghiệm" : "Đầu vào") {TextField("Văn bản hoặc URL", text: $input, axis: .vertical).lineLimit(3...8).disabled(running)}
        }
        if flow.steps.contains(where: { $0.action.usesFile }) {
            Section("Tệp đầu vào") {
                Button { selectingFile = true } label: { Label(selectedFile?.lastPathComponent ?? "Chọn ảnh, video hoặc tệp từ Files", systemImage: "folder") }.disabled(running)
                Text("Chỉ đọc bản sao tệp được bạn chọn. Tệp gốc không thay đổi.").font(.caption).foregroundStyle(.secondary)
            }
        }
        Section("Các bước") {ForEach(flow.steps) {step in Label(step.action.title, systemImage: step.action.needsApproval ? "lock.shield" : "checkmark.circle")}}
        Section {Button(running ? "Đang chạy…" : (flow.form?.buttonTitle ?? "Chạy ngay")) {start()}.disabled(running); if running {Button("Dừng", role: .cancel) {stop()}}}
        if let result {Section("Kết quả") {Text(result.output).textSelection(.enabled); ShareLink(item: result.output); ForEach(result.trace) {trace in HStack {Text(trace.action.title); Spacer(); Text("\(trace.size) B").foregroundStyle(.secondary)}}}}
        if let outputFile { Section("Tệp đầu ra") { Text(outputFile.lastPathComponent); ShareLink(item: outputFile) { Label("Lưu hoặc chia sẻ tệp", systemImage: "square.and.arrow.up") } } }
        if !error.isEmpty {Section("Lỗi") {Text(error).foregroundStyle(.orange)}}
    }.navigationTitle(flow.name).toolbar {ToolbarItem(placement: .cancellationAction) {Button("Đóng") {stop(); dismiss()}}}
    .alert("Cho phép hành động?", isPresented: $approval) {Button("Cho phép") {resolve(true)}; Button("Từ chối", role: .cancel) {resolve(false)}} message: {Text(approvalText)}
    .tint(flow.appearance?.theme.tint ?? accent)
    .onAppear { if values.isEmpty { values = flow.form?.initialValues() ?? [:] }; reloadDatabase() }
    .sheet(isPresented: $showData, onDismiss: { reloadDatabase() }) { PluginDataView(flow: flow) }
    .fileImporter(isPresented: $selectingFile, allowedContentTypes: [.item]) { selection in do { selectedFile = try PluginFiles.importCopy(selection.get(), workspace: workspace); outputFile = nil } catch { self.error = error.localizedDescription } }
    .onDisappear {stop()}}
    }
    @MainActor func reloadDatabase() { do { database = try LocalPluginData.read(flow.id) } catch { self.error = error.localizedDescription } }
    @MainActor func resolve(_ value: Bool) {let pending = decision; decision = nil; approval = false; pending?.resume(returning: value)}
    @MainActor func stop() {task?.cancel(); speech.stopSpeaking(at: .immediate); resolve(false)}
    @MainActor func confirm(_ message: String) async -> Bool {if Task.isCancelled {return false}; return await withCheckedContinuation {continuation in decision = continuation; approvalText = message; approval = true}}
    @MainActor func start() {
        let runInput: String
        do { runInput = try flow.form?.encodeInput(values) ?? input } catch { self.error = error.localizedDescription; return }
        running = true; error = ""; result = nil; outputFile = nil
        let runEndpoint = endpoint; let runModel = model
        task = Task {defer {running = false}; do {result = try await Engine().run(flow, input: runInput, notification: flow.steps.contains(where: { $0.action.usesNotification }) ? runInput : nil) { action, value, current in
        var detail = [.openURL, .httpGet].contains(action) ? "\n\(value)" : ""
        if action == .videoTrim { detail += "\nKhoảng cắt: \(value)" }
        if action == .aiText { detail = "\nGửi chỉ dẫn và \(current.utf8.count) byte văn bản tới \(runEndpoint). Có thể phát sinh phí API.\nChỉ dẫn: \(value.prefix(200))" }
        if action.usesFile { detail += "\nTệp: \((outputFile ?? selectedFile)?.lastPathComponent ?? "Chưa chọn")" }
        if action == .callPlugin { detail = "\nUUID plugin: \(value)" }
        if action == .speakText { detail = "\nĐọc to nội dung đầu ra, người xung quanh có thể nghe.\n" + String(current.prefix(180)) }
        if action.usesDatabase { detail = "\nChỉ trong dữ liệu riêng của \(flow.name). Bộ sưu tập/tham số: \(value)" + (action == .dbAppend ? "\nLưu \(current.utf8.count) byte JSON đầu vào." : "") }
        guard await confirm(action.title + detail) else {throw FlowError.denied}; try Task.checkCancellation()
        switch action {
        case .clipboardRead: return UIPasteboard.general.string ?? ""
        case .clipboardWrite: UIPasteboard.general.string = current; return current
        case .openURL: let url = try Engine.safeURL(value); guard await UIApplication.shared.open(url) else {throw FlowError.invalid("Không mở được URL.")}; return current
        case .httpGet: let data = try await Network.request(URLRequest(url: try Engine.safeURL(value), timeoutInterval: 25)); guard let text = String(data: data, encoding: .utf8) else {throw FlowError.invalid("Phản hồi không phải UTF-8.")}; return text
        case .dbAppend, .dbList, .dbCount, .dbSum, .dbLatest:
            var data = try LocalPluginData.read(flow.id)
            let answer: String
            switch action {
            case .dbAppend: try data.append(collection: value, input: current); try LocalPluginData.write(data, id: flow.id); answer = current
            case .dbList: answer = try data.jsonRecords(value)
            case .dbCount: answer = String(data.records(value).count)
            case .dbLatest: answer = try data.latest(value)
            case .dbSum:
                let args = try JSONDecoder().decode([String].self, from: Data(value.utf8))
                guard args.count == 2 else { throw FlowError.invalid("Thiếu collection hoặc key.") }
                answer = String(try data.sum(collection: args[0], field: args[1]))
            default: throw FlowError.unsupported
            }
            database = data; return answer
        case .speakText:
            guard !current.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, current.count <= 2000 else { throw FlowError.invalid("Giọng đọc cần văn bản từ 1–2000 ký tự.") }
            let language = value.isEmpty ? "vi-VN" : value
            guard let voice = AVSpeechSynthesisVoice(language: language) else { throw FlowError.invalid("Chưa có giọng \(language) trên thiết bị. Hãy tải giọng trong Cài đặt iOS.") }
            let utterance = AVSpeechUtterance(string: current); utterance.voice = voice; utterance.rate = AVSpeechUtteranceDefaultSpeechRate
            speech.speak(utterance)
            try await Task.sleep(nanoseconds: 150_000_000)
            while speech.isSpeaking { try Task.checkCancellation(); try await Task.sleep(nanoseconds: 150_000_000) }
            return current
        case .aiText:
            return try await AIService.processText(instruction: value, input: current, endpoint: runEndpoint, model: runModel, key: Vault.read(runEndpoint))
        case .callPlugin:
            guard let id = UUID(uuidString: value) else { throw FlowError.invalid("UUID plugin không hợp lệ.") }
            let library = try JSONDecoder().decode([Workflow].self, from: Data(contentsOf: FlowStore.file))
            let matches = library.filter { ($0.plugin?.id ?? $0.id) == id }
            guard matches.count == 1, let child = matches.first, child.id != flow.id, child.form == nil, !child.steps.contains(where: { $0.action.needsApproval }) else { throw FlowError.invalid("Chỉ gọi một plugin xử lý thuần, không biểu mẫu, không tác vụ bên ngoài hoặc gọi lồng.") }
            let childResult = try await Engine().run(child, input: current) { _,_,_ in throw FlowError.denied }
            return childResult.output
        case .fileWriteText:
            let url = try PluginFiles.write(Data(current.utf8), name: value.isEmpty ? "result.txt" : value, workspace: workspace)
            outputFile = url; return current
        case .fileReadText, .fileInfo, .fileRenameCopy, .photoResize, .photoCropSquare, .photoWatermark, .photoConvert, .photoOCR, .photoMetadata, .videoThumbnail, .videoAudio, .videoTrim:
            guard let source = outputFile ?? selectedFile else { throw FlowError.invalid("Hãy chọn tệp trước khi chạy.") }
            let media = try await PluginFiles.perform(action, source: source, value: value, workspace: workspace)
            if let url = media.file { outputFile = url }
            return media.text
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
        guard flow.form == nil, !flow.steps.contains(where: { $0.action.needsApproval }) else { throw FlowError.denied }
        let result = try await Engine().run(flow, input: input) { _,_,_ in throw FlowError.denied }
        return .result(value: result.output)
    }
}
struct ViePNAppShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] { AppShortcut(intent: OpenViePNIntent(), phrases: ["Open \(.applicationName)"], shortTitle: "Mở ViePN", systemImageName: "bolt.circle") }
}


struct WorkflowMap: View {
    @Binding var flow: Workflow
    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                Label("Đầu vào", systemImage: "arrow.down.circle").font(.headline).padding()
                ForEach(flow.steps) { step in
                    if let index = flow.steps.firstIndex(where: { $0.id == step.id }) {
                        Rectangle().fill(Color.secondary.opacity(0.4)).frame(width: 2, height: 22)
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(String(format: "%02d", index + 1)).font(.system(.caption, design: .monospaced)).foregroundStyle(.secondary)
                                Image(systemName: step.action.needsApproval ? "lock.shield" : "bolt.circle").foregroundStyle(accent)
                                Text(step.action.title).font(.headline)
                                Spacer()
                                Button { if let i = flow.steps.firstIndex(where: { $0.id == step.id }), i > 0 { flow.steps.swapAt(i, i - 1) } } label: { Image(systemName: "chevron.up") }.disabled(index == 0).accessibilityLabel("Di chuyển lên")
                                Button { if let i = flow.steps.firstIndex(where: { $0.id == step.id }), i + 1 < flow.steps.count { flow.steps.swapAt(i, i + 1) } } label: { Image(systemName: "chevron.down") }.disabled(index + 1 == flow.steps.count).accessibilityLabel("Di chuyển xuống")
                            }.buttonStyle(.borderless)
                            if !step.value.isEmpty { Text(step.value).font(.caption).lineLimit(4).textSelection(.enabled) }
                            if [.ifContainsSkip, .ifEqualsSkip].contains(step.action) { Label("Sai → bỏ qua \(step.extra) bước", systemImage: "arrow.triangle.branch").font(.caption).foregroundStyle(.orange) }
                        }.padding(16).frame(maxWidth: .infinity, alignment: .leading).background(.thinMaterial, in: RoundedRectangle(cornerRadius: 18))
                    }
                }
                Rectangle().fill(Color.secondary.opacity(0.4)).frame(width: 2, height: 22)
                Label("Kết quả", systemImage: "checkmark.circle").font(.headline).padding()
                if flow.steps.contains(where: { [.ifContainsSkip, .ifEqualsSkip].contains($0.action) }) {
                    Text("Sau khi di chuyển bước, hãy kiểm tra lại các điều kiện bỏ qua.").font(.caption).foregroundStyle(.orange).padding()
                }
            }.padding()
        }.navigationTitle("Sơ đồ workflow")
    }
}
struct DiagnosticsView: View {
    let flow: Workflow
    @State private var input = ""
    @State private var report = ""
    @State private var busy = false
    var body: some View {
        Form {
            Section("Kiểm tra cấu trúc") {
                let warnings = WorkflowDiagnostics.warnings(flow)
                if warnings.isEmpty { Label("Không phát hiện cảnh báo cấu trúc", systemImage: "checkmark.circle").foregroundStyle(.green) }
                ForEach(warnings.indices, id: \.self) { i in Text(warnings[i]).foregroundStyle(.orange) }
            }
            Section("Mô phỏng offline") {
                TextField("Đầu vào mẫu", text: $input, axis: .vertical).lineLimit(3...8)
                Button { simulate() } label: { Label(busy ? "Đang mô phỏng" : "Chạy thử", systemImage: "play.circle") }.disabled(busy)
                Text("Không đọc/ghi clipboard, mở URL hoặc gửi request. Không gửi dữ liệu cho AI.").font(.caption).foregroundStyle(.secondary)
            }
            if !report.isEmpty { Section("Kết quả / lỗi") { Text(report).textSelection(.enabled) } }
        }.navigationTitle("Plugin Debugger")
    }
    func simulate() {
        busy = true; report = ""
        let sample = input; let workflow = flow
        Task {
            defer { busy = false }
            do { let result = try await WorkflowDiagnostics.simulate(workflow, input: sample); report = "Đã chạy \(result.trace.count) bước.\n\n\(result.output)" }
            catch { report = error.localizedDescription }
        }
    }
}
struct RepairView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("endpoint") private var endpoint = "https://api.openai.com/v1/chat/completions"
    @AppStorage("model") private var model = "gpt-4.1-mini"
    let original: Workflow
    let apply: (Workflow) -> Void
    @State private var issue = ""
    @State private var draft: Workflow?
    @State private var error = ""
    @State private var busy = false
    @State private var confirmed = false
    var body: some View {
        NavigationStack {
            Form {
                Section("Vấn đề cần sửa") {
                    TextField("Mô tả lỗi hoặc thay đổi mong muốn", text: $issue, axis: .vertical).lineLimit(3...6)
                    Text("Tên, mô tả và mọi tham số workflow sẽ được gửi tới endpoint AI đã cấu hình. Không gửi đầu vào chạy thử hoặc đọc clipboard. Hãy xóa khóa API, mật khẩu và dữ liệu riêng tư trong tham số trước khi gửi.").font(.caption).foregroundStyle(.secondary)
                    Toggle("Tôi đã kiểm tra dữ liệu gửi đi", isOn: $confirmed)
                    Button("Gửi workflow để AI đề xuất sửa") { repair() }.disabled(busy || !confirmed || issue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || issue.count > 4000)
                    if busy { ProgressView() }
                }
                Section("Hiện tại") { ForEach(original.steps) { step in VStack(alignment: .leading) { Text(step.action.title); if !step.value.isEmpty { Text(step.value).font(.caption) }; if !step.extra.isEmpty { Text(step.extra).font(.caption) } } } }
                if let draft {
                    Section("Bản đề xuất — chưa lưu") {
                        Text(draft.name).font(.headline)
                        ForEach(draft.steps) { step in VStack(alignment: .leading) { Label(step.action.title, systemImage: step.action.needsApproval ? "lock.shield" : "bolt.circle"); if !step.value.isEmpty { Text(step.value).font(.caption) }; if !step.extra.isEmpty { Text(step.extra).font(.caption) } } }
                        Button("Áp dụng vào trình chỉnh sửa") {
                            var updated = draft; updated.id = original.id; updated.plugin = original.plugin
                            apply(updated); dismiss()
                        }
                    }
                }
                if !error.isEmpty { Section("Lỗi") { Text(error).foregroundStyle(.orange) } }
            }.navigationTitle("AI Repair").toolbar { ToolbarItem(placement: .cancellationAction) { Button("Đóng") { dismiss() } } }
        }
    }
    func repair() {
        busy = true; error = ""; draft = nil; confirmed = false
        let request = issue
        Task {
            defer { busy = false }
            do {
                var source = original; source.plugin = nil
                let json = String(decoding: try JSONEncoder().encode(source), as: UTF8.self)
                guard json.utf8.count <= 60_000 else { throw FlowError.invalid("Workflow quá dài để gửi sửa AI.") }
                draft = try await AIService.generate(prompt: "Đề xuất sửa workflow JSON sau, giữ chức năng cần thiết. Không thực thi. Yêu cầu: \(request)\nWorkflow:\n\(json)", endpoint: endpoint, model: model, key: Vault.read(endpoint))
            } catch { self.error = error.localizedDescription }
        }
    }
}
struct ActionCatalogView: View {
    @State private var search = ""
    var body: some View {
        List {
            Section { Text("\(Action.allCases.count) hành động hỗ trợ. Plugin cũ schema 1 tiếp tục chạy; biểu mẫu dùng schema 2; plugin dùng hành động mới cần phiên bản tương ứng (0.3.0–0.5.0).").font(.caption) }
            ForEach(Action.allCases.filter { search.isEmpty || $0.title.localizedCaseInsensitiveContains(search) || $0.rawValue.localizedCaseInsensitiveContains(search) }, id: \.self) { action in
                VStack(alignment: .leading, spacing: 4) {
                    Label(action.title, systemImage: action.needsApproval ? "lock.shield" : "bolt.circle").font(.headline)
                    Text(action.rawValue).font(.system(.caption, design: .monospaced)).foregroundStyle(.secondary)
                    if let label = action.parameterLabel { Text("value: \(label)").font(.caption) }
                    if let label = action.extraLabel { Text("extra: \(label)").font(.caption) }
                }
            }
        }.searchable(text: $search, prompt: "Tìm hành động").navigationTitle("Action Library")
    }
}


struct URLPluginView: View {
    @Environment(\.dismiss) private var dismiss
    let onData: (Data) -> Void
    @State private var address = ""
    @State private var busy = false
    @State private var error = ""
    var body: some View {
        NavigationStack { Form {
            Section("Nguồn plugin") {
                TextField("https://…/plugin.viepnplugin", text: $address).textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL)
                Text("Chỉ nhập URL HTTPS bạn tin cậy. File tải về không tự chạy; phải xem trước và xác nhận cài. Không gửi API key.").font(.caption)
                Button("Tải và kiểm tra plugin") { load() }.disabled(busy || address.isEmpty)
                if busy { ProgressView() }
                if !error.isEmpty { Text(error).foregroundStyle(.orange) }
            }
        }.navigationTitle("Plugin từ URL").toolbar { ToolbarItem(placement: .cancellationAction) { Button("Đóng") { dismiss() }.disabled(busy) } } }
    }
    func load() {
        busy = true; error = ""; let source = address
        Task {
            defer { busy = false }
            do {
                let data = try await Network.request(URLRequest(url: try Engine.safeURL(source), timeoutInterval: 30), limit: PluginPackage.maximumBytes)
                _ = try PluginPackage.decode(data); onData(data)
            } catch { self.error = error.localizedDescription }
        }
    }
}

struct DynamicFieldView: View {
    let field: FormField
    @Binding var value: String
    var body: some View {
        switch field.kind {
        case .text: TextField(field.label, text: $value)
        case .multiline: VStack(alignment: .leading) { Text(field.label).font(.caption); TextField(field.label, text: $value, axis: .vertical).lineLimit(3...8) }
        case .number: TextField(field.label, text: $value).keyboardType(.numbersAndPunctuation)
        case .toggle: Toggle(field.label, isOn: Binding(get: { value == "true" }, set: { value = $0 ? "true" : "false" }))
        case .choice: Picker(field.label, selection: $value) { ForEach(field.options ?? [], id: \.self) { Text($0).tag($0) } }
        }
    }
}
struct FormDesigner: View {
    @Environment(\.dismiss) private var dismiss
    @State private var draft: PluginForm
    @State private var error = ""
    let apply: (PluginForm?) -> Void
    init(form: PluginForm?, apply: @escaping (PluginForm?) -> Void) {
        _draft = State(initialValue: form ?? PluginForm(title: "Thông tin", buttonTitle: "Chạy", fields: [.init(key: "message", label: "Nội dung", kind: .multiline)]))
        self.apply = apply
    }
    var body: some View {
        NavigationStack { List {
            Section("Tiêu đề") { TextField("Tiêu đề", text: $draft.title); TextField("Nút thực thi", text: Binding(get: { draft.buttonTitle ?? "" }, set: { draft.buttonTitle = $0 })) }
            Section("Các trường") {
                ForEach(draft.fields.indices, id: \.self) { i in
                    VStack(alignment: .leading, spacing: 8) {
                        TextField("Key (ASCII)", text: $draft.fields[i].key).textInputAutocapitalization(.never)
                        TextField("Nhãn", text: $draft.fields[i].label)
                        Picker("Kiểu", selection: $draft.fields[i].kind) { ForEach(FieldKind.allCases, id: \.self) { Text($0.rawValue).tag($0) } }
                        Toggle("Bắt buộc", isOn: Binding(get: { draft.fields[i].required ?? false }, set: { draft.fields[i].required = $0 }))
                        if draft.fields[i].kind == .choice {
                            TextField("Lựa chọn, cách nhau bằng dấu |", text: Binding(get: { draft.fields[i].options?.joined(separator: "|") ?? "" }, set: { draft.fields[i].options = $0.components(separatedBy: "|") }))
                        }
                        TextField("Mặc định", text: Binding(get: { draft.fields[i].defaultValue ?? "" }, set: { draft.fields[i].defaultValue = $0.isEmpty ? nil : $0 }))
                    }
                }.onDelete { draft.fields.remove(atOffsets: $0) }
                Button("Thêm trường") { draft.fields.append(.init(key: "field_" + UUID().uuidString.prefix(8).lowercased(), label: "Trường mới")) }.disabled(draft.fields.count >= 12)
            }
            Section { Text("Đầu vào workflow là JSON gồm key và giá trị dạng chuỗi. Dùng jsonPath để đọc trường.").font(.caption); Button("Bỏ biểu mẫu", role: .destructive) { apply(nil); dismiss() } }
            if !error.isEmpty { Text(error).foregroundStyle(.orange) }
        }.navigationTitle("Form Designer").toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Hủy") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) { Button("Áp dụng") {
                do {
                    for i in draft.fields.indices { if draft.fields[i].kind != .choice { draft.fields[i].options = nil } }
                    try draft.validate(); apply(draft); dismiss()
                } catch { self.error = error.localizedDescription }
            } }
        } }
    }
}

extension AIService {
    static func processText(instruction: String, input: String, endpoint: String, model: String, key: String) async throws -> String {
        guard !key.isEmpty, !model.isEmpty, !instruction.isEmpty else { throw FlowError.invalid("Thiếu AI key, model hoặc chỉ dẫn.") }
        guard input.utf8.count + instruction.utf8.count <= 60_000 else { throw FlowError.invalid("Dữ liệu AI tối đa 60 KB.") }
        var req = URLRequest(url: try Engine.safeURL(endpoint), timeoutInterval: 60)
        req.httpMethod = "POST"; req.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization"); req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: ["model":model,"messages":[["role":"system","content":"Process the supplied text according to the user instruction. Return only text; do not execute tools."],["role":"user","content":"Chỉ dẫn:\n\(instruction)\nDữ liệu:\n\(input)"]]])
        let response = try JSONDecoder().decode(Response.self, from: await Network.request(req, limit: 300_000))
        guard let output = response.choices.first?.message.content else { throw FlowError.invalid("AI không trả nội dung.") }
        return output
    }
}

enum PluginFiles {
    static let maxFile = 100_000_000
    struct Output { let text: String; let file: URL? }
    static func directory(_ workspace: UUID) throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ViePN-" + workspace.uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }
    static func destination(_ name: String, workspace: UUID) throws -> URL {
        guard !name.isEmpty, name.utf8.count <= 120, name != ".", name != "..", !name.contains("/"), !name.contains("\\"), !name.unicodeScalars.contains(where: { CharacterSet.controlCharacters.contains($0) }) else { throw FlowError.invalid("Tên tệp không hợp lệ.") }
        let subdir = try directory(workspace).appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: subdir, withIntermediateDirectories: true)
        return subdir.appendingPathComponent(name)
    }
    static func check(_ url: URL, limit: Int = maxFile) throws {
        let v = try url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey, .isSymbolicLinkKey])
        guard v.isRegularFile == true, v.isSymbolicLink != true, let size = v.fileSize, size <= limit else { throw FlowError.invalid("Tệp không hợp lệ hoặc vượt giới hạn \(limit / 1_000_000) MB.") }
    }
    static func importCopy(_ url: URL, workspace: UUID) throws -> URL {
        let access = url.startAccessingSecurityScopedResource(); defer { if access { url.stopAccessingSecurityScopedResource() } }
        try check(url); let dest = try destination(url.lastPathComponent, workspace: workspace)
        try FileManager.default.copyItem(at: url, to: dest); try check(dest); return dest
    }
    static func write(_ data: Data, name: String, workspace: UUID) throws -> URL {
        guard data.count <= maxFile else { throw FlowError.invalid("Tệp đầu ra quá lớn.") }
        let dest = try destination(name, workspace: workspace); try data.write(to: dest, options: [.atomic, .completeFileProtection]); return dest
    }
    static func imageSource(_ url: URL) throws -> CGImageSource {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { throw FlowError.invalid("Không đọc được ảnh.") }; return source
    }
    static func image(_ source: CGImageSource, maximum: Int = 4096) throws -> UIImage {
        let options = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: maximum] as [CFString: Any]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { throw FlowError.invalid("Không giải mã được ảnh.") }
        return UIImage(cgImage: cg, scale: 1, orientation: .up)
    }
    @MainActor static func imageOutput(_ image: UIImage, format: String = "jpeg", workspace: UUID) throws -> Output {
        guard let data = format == "png" ? image.pngData() : image.jpegData(compressionQuality: 0.9) else { throw FlowError.invalid("Không mã hóa được ảnh.") }
        let file = try write(data, name: format == "png" ? "photo.png" : "photo.jpg", workspace: workspace)
        return Output(text: "Đã tạo \(file.lastPathComponent)", file: file)
    }
    static func seconds(_ value: String) throws -> Double {
        guard let x = Double(value), x.isFinite, x >= 0, x <= 86_400 else { throw FlowError.invalid("Thời điểm giây không hợp lệ.") }; return x
    }
    @MainActor static func perform(_ action: Action, source: URL, value: String, workspace: UUID) async throws -> Output {
        try check(source)
        switch action {
        case .fileReadText:
            try check(source, limit: 1_000_000); guard let text = String(data: try Data(contentsOf: source), encoding: .utf8) else { throw FlowError.invalid("Tệp không phải UTF-8.") }; return .init(text: text, file: nil)
        case .fileInfo:
            let size = try source.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
            let info: [String: Any] = ["name":source.lastPathComponent,"bytes":size,"extension":source.pathExtension]
            return .init(text: String(decoding: try JSONSerialization.data(withJSONObject: info, options: [.sortedKeys]), as: UTF8.self), file: nil)
        case .fileRenameCopy:
            let dest = try destination(value, workspace: workspace); try FileManager.default.copyItem(at: source, to: dest); return .init(text: dest.lastPathComponent, file: dest)
        case .photoMetadata:
            let image = try imageSource(source)
            let props = CGImageSourceCopyPropertiesAtIndex(image, 0, nil) as? [CFString: Any] ?? [:]
            var info: [String: Any] = ["format":CGImageSourceGetType(image).map { $0 as String } ?? "unknown"]
            for (k, name) in [(kCGImagePropertyPixelWidth,"width"),(kCGImagePropertyPixelHeight,"height"),(kCGImagePropertyOrientation,"orientation")] { if let x = props[k] as? NSNumber { info[name] = x } }
            if let exif = props[kCGImagePropertyExifDictionary] as? [CFString: Any], let date = exif[kCGImagePropertyExifDateTimeOriginal] as? String { info["dateTimeOriginal"] = date }
            return .init(text: String(decoding: try JSONSerialization.data(withJSONObject: info, options: [.sortedKeys]), as: UTF8.self), file: nil)
        case .photoOCR:
            let img = try image(imageSource(source)); guard let cg = img.cgImage else { throw FlowError.invalid("Ảnh không hợp lệ.") }
            let request = VNRecognizeTextRequest(); request.recognitionLevel = .accurate; request.usesLanguageCorrection = true
            let supported = (try? request.supportedRecognitionLanguages()) ?? []
            let languages = ["vi-VN","en-US"].filter { supported.contains($0) }; if !languages.isEmpty { request.recognitionLanguages = languages }
            try VNImageRequestHandler(cgImage: cg, options: [:]).perform([request])
            return .init(text: (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n"), file: nil)
        case .photoResize:
            guard let pixels = Int(value), (64...4096).contains(pixels) else { throw FlowError.invalid("Cạnh lớn nhất 64–4096 pixel.") }
            return try imageOutput(image(imageSource(source), maximum: pixels), workspace: workspace)
        case .photoCropSquare:
            let img = try image(imageSource(source)); guard let cg = img.cgImage else { throw FlowError.invalid("Ảnh không hợp lệ.") }
            let side = min(cg.width,cg.height)
            guard let crop = cg.cropping(to: CGRect(x: CGFloat(cg.width-side)/2, y: CGFloat(cg.height-side)/2, width: CGFloat(side), height: CGFloat(side))) else { throw FlowError.invalid("Không cắt được ảnh.") }
            return try imageOutput(UIImage(cgImage: crop), workspace: workspace)
        case .photoWatermark:
            guard !value.isEmpty, value.count <= 120 else { throw FlowError.invalid("Watermark cần 1–120 ký tự.") }
            let img = try image(imageSource(source)); let size = img.size
            let format = UIGraphicsImageRendererFormat(); format.scale = 1
            let output = UIGraphicsImageRenderer(size: size, format: format).image { _ in
                img.draw(in: CGRect(origin: .zero, size: size))
                let font = UIFont.boldSystemFont(ofSize: max(12,min(size.width,size.height)*0.045))
                let attrs: [NSAttributedString.Key: Any] = [.font:font,.foregroundColor:UIColor.white,.strokeColor:UIColor.black,.strokeWidth:-3]
                let bounds = CGRect(x: size.width*0.05,y: size.height*0.82,width: size.width*0.9,height: size.height*0.15)
                (value as NSString).draw(in: bounds, withAttributes: attrs)
            }
            return try imageOutput(output, workspace: workspace)
        case .photoConvert:
            let f = value.lowercased(); guard ["jpeg","png"].contains(f) else { throw FlowError.invalid("Chọn jpeg hoặc png.") }
            return try imageOutput(image(imageSource(source)), format: f, workspace: workspace)
        case .videoThumbnail:
            let asset = AVURLAsset(url: source); let duration = (try await asset.load(.duration)).seconds
            let t = try seconds(value.isEmpty ? "0" : value); guard duration.isFinite, t < duration else { throw FlowError.invalid("Thời điểm nằm ngoài video.") }
            let generator = AVAssetImageGenerator(asset: asset); generator.appliesPreferredTrackTransform = true; generator.maximumSize = CGSize(width: 1920,height:1920)
            let cg = (try await generator.image(at: CMTime(seconds:t,preferredTimescale:600))).image
            return try imageOutput(UIImage(cgImage: cg), workspace: workspace)
        case .videoAudio, .videoTrim:
            let asset = AVURLAsset(url: source)
            let duration = (try await asset.load(.duration)).seconds
            guard duration.isFinite, duration > 0, duration <= 3600 else { throw FlowError.invalid("Video cần có thời lượng tối đa 60 phút.") }
            let audio = action == .videoAudio
            let preset = audio ? AVAssetExportPresetAppleM4A : AVAssetExportPresetHighestQuality
            guard let session = AVAssetExportSession(asset: asset, presetName: preset) else { throw FlowError.invalid("Không hỗ trợ định dạng video.") }
            let dest = try destination(audio ? "audio.m4a" : "video.mp4", workspace: workspace)
            session.outputURL = dest; session.outputFileType = audio ? .m4a : .mp4
            if !audio {
                let range = try JSONDecoder().decode([String].self, from: Data(value.utf8))
                guard range.count == 2 else { throw FlowError.invalid("Cần thời điểm đầu và cuối.") }
                let start = try seconds(range[0]); let end = try seconds(range[1])
                guard end > start, end <= duration else { throw FlowError.invalid("Khoảng cắt không hợp lệ.") }
                session.timeRange = CMTimeRange(start: CMTime(seconds:start,preferredTimescale:600), end: CMTime(seconds:end,preferredTimescale:600))
            }
            session.fileLengthLimit = Int64(maxFile)
            await withTaskCancellationHandler(operation: { await withCheckedContinuation { (continuation: CheckedContinuation<Void,Never>) in session.exportAsynchronously { continuation.resume() } } }, onCancel: { session.cancelExport() })
            try Task.checkCancellation()
            guard session.status == .completed else { throw session.error ?? FlowError.invalid("Xuất video/âm thanh thất bại.") }
            try check(dest); return .init(text: "Đã tạo \(dest.lastPathComponent)", file: dest)
        default: throw FlowError.unsupported
        }
    }
}


extension PluginTheme {
    var tint: Color {
        switch self {
        case .midnight: return Color(red: 0.62, green: 0.70, blue: 0.95)
        case .ocean: return .cyan
        case .jade: return Color(red: 0.31, green: 0.83, blue: 0.63)
        case .rose: return .pink
        case .amber: return .orange
        case .violet: return .purple
        }
    }
}
extension PluginIcon {
    var symbol: String {
        switch self {
        case .bolt: return "bolt.fill"
        case .wallet: return "wallet.bifold.fill"
        case .notebook: return "book.closed.fill"
        case .checklist: return "checklist"
        case .camera: return "camera.fill"
        case .chart: return "chart.bar.xaxis"
        case .heart: return "heart.fill"
        case .sparkles: return "sparkles"
        }
    }
}
struct MiniAppHero: View {
    let name: String
    let appearance: PluginAppearance
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("VIEPN  /  MINI APP", systemImage: appearance.icon.symbol).font(.caption.monospaced().weight(.semibold)).foregroundStyle(appearance.theme.tint)
            Text(name).font(.system(.largeTitle, design: .rounded).weight(.bold))
            if let subtitle = appearance.subtitle, !subtitle.isEmpty { Text(subtitle).font(.subheadline).foregroundStyle(.secondary) }
        }.frame(maxWidth: .infinity, alignment: .leading).padding(22)
        .background(LinearGradient(colors: [appearance.theme.tint.opacity(0.24), Color(.secondarySystemBackground)], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 24))
        .overlay(alignment: .topTrailing) { Image(systemName: appearance.icon.symbol).font(.system(size: 54)).foregroundStyle(appearance.theme.tint.opacity(0.10)).padding(14).accessibilityHidden(true) }
    }
}
struct AppearanceDesigner: View {
    @Environment(\.dismiss) private var dismiss
    let name: String
    let apply: (PluginAppearance?) -> Void
    @State private var draft: PluginAppearance
    @State private var hasDashboard: Bool
    @State private var collection: String
    @State private var field: String
    @State private var label: String
    @State private var error = ""
    init(name: String, appearance: PluginAppearance?, apply: @escaping (PluginAppearance?) -> Void) {
        self.name = name; self.apply = apply
        _draft = State(initialValue: appearance ?? .init())
        _hasDashboard = State(initialValue: appearance?.dashboard != nil)
        _collection = State(initialValue: appearance?.dashboard?.collection ?? "records")
        _field = State(initialValue: appearance?.dashboard?.amountField ?? "")
        _label = State(initialValue: appearance?.dashboard?.amountLabel ?? "")
    }
    var body: some View {
        NavigationStack { Form {
            Section { MiniAppHero(name: name, appearance: draft) }.listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
            Section("Thiết kế") {
                Picker("Màu chủ đề", selection: $draft.theme) { ForEach(PluginTheme.allCases, id: \.self) { theme in Label(theme.rawValue.capitalized, systemImage: "circle.fill").foregroundStyle(theme.tint).tag(theme) } }
                Picker("Biểu tượng", selection: $draft.icon) { ForEach(PluginIcon.allCases, id: \.self) { icon in Label(icon.rawValue, systemImage: icon.symbol).tag(icon) } }
                TextField("Tiêu đề phụ", text: Binding(get: { draft.subtitle ?? "" }, set: { draft.subtitle = $0 }))
            }
            Section("Dashboard dữ liệu") {
                Toggle("Hiển thị dashboard", isOn: $hasDashboard)
                if hasDashboard {
                    TextField("Collection", text: $collection).textInputAutocapitalization(.never).autocorrectionDisabled()
                    TextField("Key trường số (tùy chọn)", text: $field).textInputAutocapitalization(.never).autocorrectionDisabled()
                    TextField("Tên chỉ số tổng", text: $label)
                    Text("Dashboard đọc dữ liệu cục bộ, không gửi tới AI. Collection cần khớp dbAppend.").font(.caption).foregroundStyle(.secondary)
                }
            }
            Section { Button("Bỏ thiết kế riêng", role: .destructive) { apply(nil); dismiss() } }
            if !error.isEmpty { Text(error).foregroundStyle(.orange) }
        }.navigationTitle("Mini App Design").toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Hủy") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) { Button("Áp dụng") { do {
                draft.dashboard = hasDashboard ? .init(collection: collection, amountField: field.isEmpty ? nil : field, amountLabel: label.isEmpty ? nil : label) : nil
                try draft.validate(); apply(draft); dismiss()
            } catch { self.error = error.localizedDescription } } }
        } }
    }
}

@MainActor enum LocalPluginData {
    static func path(_ id: UUID) throws -> URL {
        let base = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        let folder = base.appendingPathComponent("PluginDatabases", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.protectionKey: FileProtectionType.complete])
        return folder.appendingPathComponent(id.uuidString + ".json")
    }
    static func read(_ id: UUID) throws -> PluginDatabase {
        let url = try path(id)
        guard FileManager.default.fileExists(atPath: url.path) else { return PluginDatabase() }
        let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        guard size <= PluginDatabase.maxBytes else { throw FlowError.tooLarge }
        let data = try JSONDecoder().decode(PluginDatabase.self, from: Data(contentsOf: url))
        try data.validate(); return data
    }
    static func write(_ db: PluginDatabase, id: UUID) throws {
        try db.validate()
        try JSONEncoder().encode(db).write(to: path(id), options: [.atomic, .completeFileProtection])
    }
    static func erase(_ id: UUID) throws {
        let url = try path(id); if FileManager.default.fileExists(atPath: url.path) { try FileManager.default.removeItem(at: url) }
    }
}
struct MiniDashboard: View {
    let database: PluginDatabase
    let spec: PluginDashboard
    var records: [PluginRecord] { database.records(spec.collection) }
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("BẢN GHI").font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                    Text(records.count, format: .number).font(.system(.title, design: .rounded).bold()).monospacedDigit()
                }.frame(maxWidth: .infinity, alignment: .leading)
                if let field = spec.amountField {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(spec.amountLabel ?? "TỔNG").font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                        if let sum = try? database.sum(collection: spec.collection, field: field) { Text(sum, format: .number.precision(.fractionLength(0...2))).font(.system(.title2, design: .rounded).bold()).monospacedDigit() }
                        else { Text("Dữ liệu số lỗi").font(.caption).foregroundStyle(.orange) }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            if let field = spec.amountField {
                let recent = Array(records.suffix(7))
                let amounts = recent.compactMap { record -> Double? in guard let v = record.fields[field], let n = Double(v), n.isFinite else { return nil }; return n }
                if amounts.count == recent.count && !amounts.isEmpty && amounts.allSatisfy({ $0 >= 0 }) {
                    let maxValue = max(amounts.max() ?? 1, 1)
                    Text("7 bản ghi gần nhất").font(.caption).foregroundStyle(.secondary)
                    HStack(alignment: .bottom, spacing: 8) {
                        ForEach(amounts.indices, id: \.self) { i in
                            RoundedRectangle(cornerRadius: 5).fill(Color.accentColor.opacity(0.85))
                                .frame(height: max(2, CGFloat(amounts[i] / maxValue) * 68))
                                .accessibilityLabel(Text(amounts[i], format: .number))
                        }
                    }.frame(height: 70, alignment: .bottom)
                }
            }
            if records.isEmpty { Text("Chưa có dữ liệu. Chạy plugin để lưu bản ghi đầu tiên.").font(.caption).foregroundStyle(.secondary) }
            else {
                Text("Mới nhất").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                ForEach(Array(records.suffix(3).reversed())) { record in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(record.createdAt).font(.caption2).foregroundStyle(.secondary)
                        ForEach(record.fields.keys.sorted(), id: \.self) { key in LabeledContent(key, value: record.fields[key] ?? "").font(.caption).lineLimit(2) }
                    }.padding(.vertical, 5)
                }
            }
        }.padding(.vertical, 6)
    }
}
@MainActor struct PluginDataView: View {
    @Environment(\.dismiss) private var dismiss
    let flow: Workflow
    @State private var db = PluginDatabase()
    @State private var error = ""
    @State private var clear = false
    @State private var pendingRecord: PluginRecord?
    @State private var pendingCollection = ""
    var body: some View {
        NavigationStack { List {
            if db.collections.isEmpty { Text("Chưa có dữ liệu.").foregroundStyle(.secondary) }
            ForEach(db.collections.keys.sorted(), id: \.self) { collection in
                Section(collection) {
                    ForEach(db.records(collection).reversed()) { record in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(record.createdAt).font(.caption).foregroundStyle(.secondary)
                            ForEach(record.fields.keys.sorted(), id: \.self) { key in LabeledContent(key, value: record.fields[key] ?? "").textSelection(.enabled) }
                            Button("Xóa bản ghi", role: .destructive) { pendingCollection = collection; pendingRecord = record }.font(.caption)
                        }
                    }
                }
            }
            if !db.collections.isEmpty { Section {
                if let json = try? JSONEncoder().encode(db), let text = String(data: json, encoding: .utf8) { ShareLink(item: text) { Label("Chia sẻ bản sao JSON", systemImage: "square.and.arrow.up") } }
                Button("Xóa toàn bộ dữ liệu plugin", role: .destructive) { clear = true }
            } }
            if !error.isEmpty { Text(error).foregroundStyle(.orange) }
        }.navigationTitle("Dữ liệu riêng").toolbar { ToolbarItem(placement: .confirmationAction) { Button("Đóng") { dismiss() } } }
        .onAppear { refresh() }
        .confirmationDialog("Xóa tất cả bản ghi của plugin này?", isPresented: $clear, titleVisibility: .visible) {
            Button("Xóa dữ liệu", role: .destructive) { do { try LocalPluginData.erase(flow.id); db = PluginDatabase() } catch { self.error = error.localizedDescription } }
        }
        .alert("Xóa bản ghi?", isPresented: Binding(get: { pendingRecord != nil }, set: { if !$0 { pendingRecord = nil } })) {
            Button("Xóa", role: .destructive) { if let record = pendingRecord { do { var copy = db; copy.remove(collection: pendingCollection, id: record.id); try LocalPluginData.write(copy, id: flow.id); db = copy } catch { self.error = error.localizedDescription } }; pendingRecord = nil }
            Button("Hủy", role: .cancel) { pendingRecord = nil }
        } }
    }
    func refresh() { do { db = try LocalPluginData.read(flow.id) } catch { self.error = error.localizedDescription } }
}

struct GalleryEntry: Identifiable {
    let id: UUID
    let category: String
    let workflow: Workflow
    var package: PluginPackage {
        var copy = workflow; copy.id = id
        return PluginPackage(workflow: copy, author: "ViePN", revision: 1)
    }
}
enum BuiltinGallery {
    static let entries: [GalleryEntry] = {
        var expense = Workflow(name: "Sổ chi tiêu", summary: "Lưu khoản chi và xem tổng theo dữ liệu trên máy.", steps: [.init(action: .dbAppend, value: "expenses"), .init(action: .dbSum, value: "expenses", extra: "amount"), .init(action: .prepend, value: "Tổng chi: "), .init(action: .append, value: " đ")])
        expense.form = .init(title: "Khoản chi mới", buttonTitle: "Lưu khoản chi", fields: [.init(key:"amount", label:"Số tiền (VND)",kind:.number,required:true),.init(key:"category",label:"Danh mục",kind:.choice,defaultValue:"Ăn uống",options:["Ăn uống","Di chuyển","Mua sắm","Khác"]),.init(key:"note",label:"Ghi chú",kind:.multiline)])
        expense.appearance = .init(theme:.jade,icon:.wallet,subtitle:"Ghi lại khoản chi hằng ngày",dashboard:.init(collection:"expenses",amountField:"amount",amountLabel:"Tổng chi (đ)"))
        var journal = Workflow(name:"Nhật ký cảm xúc",summary:"Ghi lại cảm xúc và câu chuyện mỗi ngày, offline.",steps:[.init(action:.dbAppend,value:"journal"),.init(action:.dbCount,value:"journal"),.init(action:.prepend,value:"Số trang nhật ký: ")])
        journal.form = .init(title:"Hôm nay của bạn",buttonTitle:"Lưu nhật ký",fields:[.init(key:"mood",label:"Cảm xúc",kind:.choice,defaultValue:"Bình yên",options:["Bình yên","Vui","Buồn","Mệt","Hy vọng"]),.init(key:"story",label:"Câu chuyện",kind:.multiline,required:true)])
        journal.appearance = .init(theme:.rose,icon:.heart,subtitle:"Khoảnh khắc chỉ dành cho bạn",dashboard:.init(collection:"journal"))
        var tasks = Workflow(name:"Sổ công việc",summary:"Lưu việc cần làm và mức ưu tiên. Xóa bản ghi khi không cần.",steps:[.init(action:.dbAppend,value:"tasks"),.init(action:.dbCount,value:"tasks"),.init(action:.prepend,value:"Công việc đã lưu: ")])
        tasks.form = .init(title:"Việc mới",buttonTitle:"Thêm công việc",fields:[.init(key:"task",label:"Tên việc",kind:.text,required:true),.init(key:"priority",label:"Ưu tiên",kind:.choice,defaultValue:"Bình thường",options:["Bình thường","Cao","Khẩn"]),.init(key:"note",label:"Chi tiết",kind:.multiline)])
        tasks.appearance = .init(theme:.ocean,icon:.checklist,subtitle:"Sắp xếp những việc quan trọng",dashboard:.init(collection:"tasks"))
        var photo = Workflow(name:"Photo Quick Studio",summary:"Chọn ảnh, crop vuông và đóng dấu.",steps:[.init(action:.photoCropSquare),.init(action:.photoWatermark,value:"ViePN"),.init(action:.showResult)])
        photo.appearance = .init(theme:.violet,icon:.camera,subtitle:"Ảnh đẹp chỉ qua vài thao tác")
        var clean = Workflow(name:"Text Lab",summary:"Bỏ dấu, chuẩn hóa khoảng trắng, viết hoa.",steps:[.init(action:.normalizeWhitespace),.init(action:.removeDiacritics),.init(action:.uppercase)])
        clean.appearance = .init(theme:.amber,icon:.bolt,subtitle:"Xử lý văn bản offline")
        let definitions: [(String, String, Workflow)] = [
            ("c5260874-bd29-4a25-99a5-4137aa1fa51d","Cá nhân",expense),
            ("5de5d70c-65b0-46d0-b0e0-e95308eb350e","Cá nhân",journal),
            ("7139c5ef-dbd9-4698-99d4-107a80532917","Năng suất",tasks),
            ("5f20764c-e894-4660-9f04-5e50292a6fc3","Ảnh & video",photo),
            ("3bc96e2d-1253-4f66-99df-d51ef397aa82","Năng suất",clean)
        ]
        return definitions.compactMap { item in UUID(uuidString:item.0).map { GalleryEntry(id:$0, category:item.1, workflow:item.2) } }
    }()
}
struct PluginGallery: View {
    @EnvironmentObject var store: FlowStore
    @State private var category = "Tất cả"
    @State private var search = ""
    var body: some View {
        ScrollView { VStack(alignment: .leading, spacing: 18) {
            Text("Khám phá Mini Apps").font(.largeTitle.bold())
            Text("Kho mẫu tích hợp, cài offline, không cần API key. Mỗi plugin sẽ được kiểm tra trước khi cài.").font(.subheadline).foregroundStyle(.secondary)
            Picker("Danh mục", selection: $category) { ForEach(["Tất cả","Cá nhân","Năng suất","Ảnh & video"], id: \.self) { Text($0).tag($0) } }.pickerStyle(.menu)
            ForEach(BuiltinGallery.entries.filter { (category == "Tất cả" || category == $0.category) && (search.isEmpty || $0.workflow.name.localizedCaseInsensitiveContains(search)) }) { entry in
                VStack(alignment: .leading, spacing: 10) {
                    MiniAppHero(name: entry.workflow.name, appearance: entry.workflow.appearance ?? .init())
                    Text(entry.workflow.summary).font(.subheadline).foregroundStyle(.secondary)
                    let installed = store.flows.first { $0.plugin?.id == entry.id }
                    Button {
                        do { try store.preparePlugin(entry.package.encode()) } catch { store.error = error.localizedDescription }
                    } label: { Label(installed == nil ? "Xem & cài đặt" : ((installed?.plugin?.revision ?? 0) < entry.package.revision ? "Xem cập nhật" : "Xem & cài lại"), systemImage: installed == nil ? "arrow.down.circle" : "checkmark.circle").frame(maxWidth: .infinity) }.buttonStyle(.bordered).disabled((installed?.plugin?.revision ?? 0) > entry.package.revision)
                }.padding(12).background(.thinMaterial, in: RoundedRectangle(cornerRadius: 20))
            }
        }.padding() }.navigationTitle("Plugin Store").searchable(text: $search)
    }
}
struct SDKTextDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.plainText] }
    var content: String
    init(content: String) { self.content = content }
    init(configuration: ReadConfiguration) throws { content = String(decoding: configuration.file.regularFileContents ?? Data(), as: UTF8.self) }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: Data(content.utf8)) }
}
struct SDKExportView: View {
    @State private var exporting = false
    @State private var request = ""
    @State private var error = ""
    @State private var document = SDKTextDocument(content: "")
    var prompt: String { PluginPackage.aiInstruction + "\n\nYêu cầu người dùng:\n" + request }
    var body: some View {
        Form {
            Section("Tạo plugin bằng AI bên ngoài") {
                TextField("Mô tả công cụ muốn tạo", text: $request, axis: .vertical).lineLimit(3...8)
                Text("Bộ hướng dẫn gồm schema, toàn bộ hành động và yêu cầu của bạn. Không chứa API key hay dữ liệu plugin đã lưu.").font(.caption)
                Button("Xuất hướng dẫn .txt") { document = SDKTextDocument(content: prompt); exporting = true }
                Button("Sao chép prompt") { UIPasteboard.general.string = prompt }
                ShareLink(item: prompt) { Label("Chia sẻ prompt", systemImage: "square.and.arrow.up") }
            }
            Section("Bước tiếp theo") { Text("Gửi file hướng dẫn vào AI trên máy tính, yêu cầu xuất .viepnplugin, chuyển file sang iPhone và nhập qua Thư viện. SDK đầy đủ (JSON schema và validator Python) có trong repository.") }
            if !error.isEmpty { Text(error).foregroundStyle(.orange) }
        }.navigationTitle("SDK Creator").fileExporter(isPresented:$exporting,document:document,contentType:.plainText,defaultFilename:"ViePN-AI-SDK-0.5.0") { result in if case .failure(let error) = result { self.error = error.localizedDescription } }
    }
}


// Persistent foreground request bridges App Intents and the SwiftUI scene, including cold launches.
@MainActor enum ShortcutLaunchRequest {
    static let notification = Notification.Name("ViePN.OpenInstalledWorkflow")
    private static let key = "viepn.pendingWorkflowLaunch"
    static func request(_ id: UUID) {
        UserDefaults.standard.set(id.uuidString, forKey: key)
        NotificationCenter.default.post(name: notification, object: nil)
    }
    static func consume() -> UUID? {
        let value = UserDefaults.standard.string(forKey: key)
        UserDefaults.standard.removeObject(forKey: key)
        return value.flatMap { UUID(uuidString: $0) }
    }
}

struct ViePNWorkflowEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Plugin ViePN"
    static var defaultQuery = ViePNWorkflowQuery()
    let id: UUID
    let name: String
    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }
}

struct ViePNWorkflowQuery: EntityStringQuery {
    private func load() throws -> [ViePNWorkflowEntity] {
        let file = URL.documentsDirectory.appendingPathComponent("workflows.json")
        guard FileManager.default.fileExists(atPath: file.path) else { return [] }
        let workflows = try JSONDecoder().decode([Workflow].self, from: Data(contentsOf: file))
        return workflows.map { ViePNWorkflowEntity(id: $0.id, name: $0.name) }
    }
    func entities(for identifiers: [UUID]) async throws -> [ViePNWorkflowEntity] {
        let all = try load()
        return identifiers.compactMap { id in all.first { $0.id == id } }
    }
    func suggestedEntities() async throws -> [ViePNWorkflowEntity] { try load() }
    func entities(matching string: String) async throws -> [ViePNWorkflowEntity] {
        try load().filter { string.isEmpty || $0.name.localizedCaseInsensitiveContains(string) }
    }
}

struct OpenInstalledViePNIntent: AppIntent {
    static var title: LocalizedStringResource = "Mở plugin ViePN"
    static var description = IntentDescription("Mở đúng giao diện plugin đã cài. Không tự thực hiện các hành động hoặc cấp quyền.")
    static var openAppWhenRun: Bool = true
    @Parameter(title: "Plugin") var plugin: ViePNWorkflowEntity
    static var parameterSummary: some ParameterSummary { Summary("Mở \(\.$plugin)") }
    @MainActor func perform() async throws -> some IntentResult {
        let workflows = try JSONDecoder().decode([Workflow].self, from: Data(contentsOf: FlowStore.file))
        _ = try WorkflowLaunchLink.resolve(plugin.id, in: workflows)
        ShortcutLaunchRequest.request(plugin.id)
        return .result()
    }
}

struct HomeScreenSetup: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    let flow: Workflow
    @State private var copied = false
    @State private var error = ""
    var url: URL { WorkflowLaunchLink.url(for: flow.id) }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(spacing: 8) {
                        Image(systemName: flow.appearance?.icon.symbol ?? "bolt.fill")
                            .font(.system(size: 36, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 76, height: 76)
                            .background(LinearGradient(colors: [flow.appearance?.theme.tint ?? accent, (flow.appearance?.theme.tint ?? accent).opacity(0.45)], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 20))
                        Text(flow.name).font(.caption.weight(.medium)).lineLimit(2)
                        Text("Minh họa biểu tượng trên màn hình chính").font(.caption2).foregroundStyle(.secondary)
                    }.frame(maxWidth: .infinity).padding(20)
                    Text("Thêm ra màn hình chính").font(.title2.bold())
                    Text("Tạo một phím tắt Apple mở trực tiếp plugin này. Chọn tên và ảnh biểu tượng khi thêm ra màn hình chính; không cần cài IPA khác.").foregroundStyle(.secondary)
                    instruction("1", "Tạo phím tắt Apple", "Mở trình tạo phím tắt từ nút bên dưới.")
                    instruction("2", "Chọn hành động", "Tìm “Mở plugin ViePN”, chọn plugin “\(flow.name)”.")
                    instruction("3", "Thêm biểu tượng", "Trong trình sửa phím tắt, mở Chi tiết hoặc menu tên phím tắt, chọn Thêm vào màn hình chính. Đặt tên và chọn icon rồi nhấn Thêm.")
                    Button {
                        guard let target = URL(string: "shortcuts://create-shortcut") else { return }
                        openURL(target) { accepted in if !accepted { error = "Không mở được Phím tắt Apple. Hãy mở ứng dụng Phím tắt thủ công." } }
                    } label: { Label("Mở trình tạo phím tắt Apple", systemImage: "arrow.up.forward.app").frame(maxWidth: .infinity) }.buttonStyle(.borderedProminent)
                    Divider()
                    Text("Phương án dự phòng: liên kết trực tiếp").font(.headline)
                    Text("Nếu không thấy hành động ViePN, sao chép URL bên dưới, tạo phím tắt Apple có hành động Mở URL (Open URLs), dán URL và thêm ra màn hình chính.").font(.subheadline).foregroundStyle(.secondary)
                    Text(url.absoluteString).font(.system(.caption, design: .monospaced)).textSelection(.enabled)
                    Button { UIPasteboard.general.string = url.absoluteString; copied = true } label: { Label(copied ? "Đã sao chép liên kết" : "Sao chép liên kết plugin", systemImage: copied ? "checkmark" : "doc.on.doc").frame(maxWidth: .infinity) }.buttonStyle(.bordered)
                    Text("Biểu tượng mở màn hình chạy plugin; bạn vẫn nhập dữ liệu và xác nhận các hành động nhạy cảm. Đổi tên hoặc cập nhật plugin giữ ID không làm hỏng liên kết. Nếu xóa và cài lại, hãy tạo lại biểu tượng.").font(.caption).foregroundStyle(.secondary)
                    if !error.isEmpty { Text(error).foregroundStyle(.orange) }
                }.padding(24)
            }.navigationTitle("Màn hình chính").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Đóng") { dismiss() } } }
        }
    }
    func instruction(_ number: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(number).font(.headline).frame(width: 28,height: 28).background(Color.accentColor.opacity(0.18), in: Circle())
            VStack(alignment: .leading, spacing: 4) { Text(title).font(.headline); Text(detail).font(.subheadline).foregroundStyle(.secondary) }
        }
    }
}


/// Receives explicit text from a user-configured Apple Shortcuts automation, without opening UI.
struct ProcessViePNNotificationIntent: AppIntent {
    static var title: LocalizedStringResource = "Xử lý thông báo ViePN"
    static var description = IntentDescription("Nhận nội dung thông báo từ Phím tắt, xử lý offline và trả văn bản. Không đọc thông báo hệ thống trực tiếp.")
    @Parameter(title: "Plugin") var plugin: ViePNWorkflowEntity
    @Parameter(title: "Nội dung thông báo") var body: String
    static var parameterSummary: some ParameterSummary { Summary("Xử lý \(\.$body) bằng \(\.$plugin)") }
    @MainActor func perform() async throws -> some IntentResult & ReturnsValue<String> {
        let workflows = try JSONDecoder().decode([Workflow].self, from: Data(contentsOf: FlowStore.file))
        let workflow = try WorkflowLaunchLink.resolve(plugin.id, in: workflows)
        let output = try await NotificationAutomation.process(workflow, body: body)
        return .result(value: output)
    }
}
enum NotificationTemplates {
    static let id = UUID(uuidString: "8e8f9c7d-bc4b-46a0-9219-e2dce1bde9fc")!
    static var workflow: Workflow {
        Workflow(name:"Đọc tiền nhận VND",summary:"Mẫu cho thông báo có dấu + và số nguyên VND. Chỉ nhận đúng một kết quả; không dùng AI.",steps:[
            .init(action:.notificationReceived), .init(action:.notificationBody),
            .init(action:.regexMatch,value:#"(?i)\+[ \t]{0,2}([0-9]{1,3}[.,][0-9]{3}[.,][0-9]{3}|[0-9]{1,3}[.,][0-9]{3}|[0-9]{1,12})[ \t]{0,3}(?:VND|VNĐ|đ)"#,extra:"1"),
            .init(action:.regexReplace,value:"[.,]",extra:""),
            .init(action:.prepend,value:"Bạn vừa nhận "), .init(action:.append,value:" đồng"), .init(action:.showResult)
        ])
    }
    static var package: PluginPackage { var flow = workflow; flow.id = id; return .init(workflow:flow,author:"ViePN",revision:1) }
}
struct NotificationSetupView: View {
    @EnvironmentObject var store: FlowStore
    @State private var sample = "TK 1234 +1.250.000 VND; SD 9.000.000 VND"
    @State private var output = ""
    @State private var busy = false
    @State private var error = ""
    var body: some View {
        Form {
            Section("iOS 27 trở lên") {
                Text("Tạo tự động hóa trong Phím tắt Apple: Khi nhận thông báo → chọn đúng ứng dụng ngân hàng và bộ lọc → bật Automation / chạy ngay nếu có.")
                Text("Thêm hành động Xử lý thông báo ViePN, chọn plugin Đọc tiền nhận VND, truyền biến Nội dung (Body/Message) của thông báo. Thêm Đọc văn bản (Speak Text) của Apple, chọn tiếng Việt và truyền kết quả ViePN.")
                Text("Nếu iOS không cung cấp Body, hoặc thông báo bị ẩn nội dung, plugin không thể tự lấy nội dung. iOS cũ có thể dùng trigger Tin nhắn/Email nếu phù hợp.").font(.caption).foregroundStyle(.secondary)
                ShortcutsLink()
            }
            Section("Plugin mẫu") {
                Text("Chỉ hỗ trợ mẫu tiền nhận có dấu + và đơn vị VND/VNĐ/đ, không đọc số dư hoặc OTP. Điều chỉnh Regex theo mẫu thực tế của ngân hàng. Không dùng để xác minh giao dịch.")
                Button("Xem & cài plugin đọc tiền") { do { try store.preparePlugin(NotificationTemplates.package.encode()) } catch { self.error = error.localizedDescription } }
            }
            Section("Chạy thử offline") {
                TextField("Dán nội dung mẫu đã ẩn thông tin cá nhân", text:$sample, axis:.vertical).lineLimit(3...8)
                Button("Thử trích xuất số tiền") { test() }.disabled(busy)
                if !output.isEmpty { Text(output).textSelection(.enabled) }
                if !error.isEmpty { Text(error).foregroundStyle(.orange) }
            }
            Section("Quyền riêng tư") {
                Text("ViePN không có listener thông báo, không lưu nội dung, không gửi AI hoặc mạng khi dùng hành động automation. Đọc to có thể lộ số tiền; hãy cân nhắc môi trường và quyền chạy khi khóa máy.")
            }
        }.navigationTitle("Smart Notification")
    }
    func test() {
        busy = true; error = ""; output = ""; let text = sample
        Task { defer { busy = false }; do { output = try await NotificationAutomation.process(NotificationTemplates.workflow,body:text) } catch { self.error = error.localizedDescription } }
    }
}


// Native quick actions share the existing validated foreground launch path.
@MainActor enum LauncherPins {
    static let key = "viepn.home.quickPins"
    static let type = "com.viepn.ailife.openPlugin"
    static func load() -> [UUID] { (UserDefaults.standard.stringArray(forKey:key) ?? []).compactMap { UUID(uuidString:$0) } }
    static func save(_ pins: [UUID]) { UserDefaults.standard.set(pins.map(\.uuidString),forKey:key) }
    static func publish(_ pins: [UUID], flows: [Workflow]) {
        UIApplication.shared.shortcutItems = pins.compactMap { id in
            guard let flow = flows.first(where: { $0.id == id }) else { return nil }
            return UIApplicationShortcutItem(type:type, localizedTitle:String(flow.name.prefix(40)), localizedSubtitle:"Mở plugin ViePN", icon:UIApplicationShortcutIcon(systemImageName:flow.appearance?.icon.symbol ?? "bolt.fill"),userInfo:["id": id.uuidString as NSString])
        }.prefix(4).map { $0 }
    }
    static func handle(_ item: UIApplicationShortcutItem) -> Bool {
        guard item.type == type, let raw = item.userInfo?["id"] as? String, let id = UUID(uuidString:raw) else { return false }
        ShortcutLaunchRequest.request(id); return true
    }
}
@MainActor final class ViePNLauncherDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let config = UISceneConfiguration(name:nil,sessionRole:connectingSceneSession.role)
        if connectingSceneSession.role == .windowApplication { config.delegateClass = ViePNLauncherSceneDelegate.self }
        return config
    }
    func application(_ application: UIApplication, performActionFor shortcutItem: UIApplicationShortcutItem, completionHandler: @escaping (Bool) -> Void) {
        completionHandler(LauncherPins.handle(shortcutItem))
    }
}
@MainActor final class ViePNLauncherSceneDelegate: NSObject, UIWindowSceneDelegate {
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        if let item = connectionOptions.shortcutItem { _ = LauncherPins.handle(item) }
    }
    func windowScene(_ windowScene: UIWindowScene, performActionFor shortcutItem: UIApplicationShortcutItem, completionHandler: @escaping (Bool) -> Void) {
        completionHandler(LauncherPins.handle(shortcutItem))
    }
}

enum LauncherIconStyle: String, CaseIterable, Identifiable {
    case gradient, solid, minimal
    var id: String { rawValue }
    var title: String { switch self { case .gradient: return "Gradient"; case .solid: return "Solid"; case .minimal: return "Minimal" } }
}
@MainActor enum LauncherIconRenderer {
    static func render(theme: PluginTheme, icon: PluginIcon, style: LauncherIconStyle) throws -> Data {
        let size = CGSize(width:180,height:180)
        let format = UIGraphicsImageRendererFormat(); format.scale = 1; format.opaque = true
        let tint = UIColor(theme.tint)
        let image = UIGraphicsImageRenderer(size:size,format:format).image { ctx in
            let bounds = CGRect(origin:.zero,size:size)
            let bg = UIColor(red:0.045,green:0.065,blue:0.11,alpha:1)
            (style == .solid ? tint : bg).setFill(); ctx.fill(bounds)
            if style == .gradient {
                let colors = [tint.cgColor,bg.cgColor] as CFArray
                if let gradient = CGGradient(colorsSpace:CGColorSpaceCreateDeviceRGB(),colors:colors,locations:[0,1]) {
                    ctx.cgContext.drawLinearGradient(gradient,start:CGPoint(x:0,y:0),end:CGPoint(x:180,y:180),options:[])
                }
            }
            let config = UIImage.SymbolConfiguration(pointSize:76,weight:.semibold)
            let color = style == .minimal ? tint : UIColor.white
            if let symbol = UIImage(systemName:icon.symbol,withConfiguration:config)?.withTintColor(color,renderingMode:.alwaysOriginal) {
                let factor = min(94 / symbol.size.width,94 / symbol.size.height)
                let w = symbol.size.width*factor, h = symbol.size.height*factor
                symbol.draw(in:CGRect(x:(180-w)/2,y:(180-h)/2,width:w,height:h))
            }
        }
        guard let data = image.pngData(), data.count <= 256_000 else { throw FlowError.invalid("Icon quá lớn.") }; return data
    }
    static func photo(_ data: Data) throws -> Data {
        guard data.count <= 20_000_000,
              let source = CGImageSourceCreateWithData(data as CFData,nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source,0,[kCGImageSourceCreateThumbnailFromImageAlways:true,kCGImageSourceCreateThumbnailWithTransform:true,kCGImageSourceThumbnailMaxPixelSize:720] as CFDictionary) else { throw FlowError.invalid("Ảnh không hợp lệ hoặc quá 20 MB.") }
        let ui = UIImage(cgImage:image)
        let format = UIGraphicsImageRendererFormat(); format.scale = 1; format.opaque = true
        let rendered = UIGraphicsImageRenderer(size:CGSize(width:180,height:180),format:format).image { ctx in
            UIColor.black.setFill(); ctx.fill(CGRect(x:0,y:0,width:180,height:180))
            let scale = max(180/ui.size.width,180/ui.size.height)
            let w = ui.size.width*scale, h = ui.size.height*scale
            ui.draw(in:CGRect(x:(180-w)/2,y:(180-h)/2,width:w,height:h))
        }
        guard let png = rendered.pngData(), png.count <= 256_000 else { throw FlowError.invalid("Không thể tạo PNG icon.") }; return png
    }
}
struct LauncherProfileDocument: FileDocument {
    static var readableContentTypes: [UTType] { [UTType(filenameExtension:"mobileconfig") ?? .xml] }
    var data: Data
    init(data:Data) { self.data = data }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents:data) }
}
struct LauncherStudio: View {
    @EnvironmentObject var store: FlowStore
    @Environment(\.dismiss) private var dismiss
    let flow: Workflow?
    @State private var selected: Set<UUID> = []
    @State private var name: String
    @State private var theme: PluginTheme
    @State private var icon: PluginIcon
    @State private var style: LauncherIconStyle = .gradient
    @State private var photo: PhotosPickerItem?
    @State private var customPNG: Data?
    @State private var previewPNG: Data?
    @State private var error = ""
    @State private var exported: URL?
    @State private var document: LauncherProfileDocument?
    @State private var exporting = false
    @State private var fallback = false
    @State private var designing = false
    @AppStorage("endpoint") private var endpoint = "https://api.openai.com/v1/chat/completions"
    @AppStorage("model") private var model = "gpt-4.1-mini"
    init(flow: Workflow?) {
        self.flow = flow
        _name = State(initialValue:String((flow?.name ?? "").prefix(40)))
        _theme = State(initialValue:flow?.appearance?.theme ?? .midnight)
        _icon = State(initialValue:flow?.appearance?.icon ?? .bolt)
    }
    var body: some View {
        NavigationStack { Form {
            if let flow {
                Section("Biểu tượng") {
                    VStack(spacing:8) {
                        if let data = customPNG ?? previewPNG, let image = UIImage(data:data) {
                            Image(uiImage:image).resizable().frame(width:88,height:88).clipShape(RoundedRectangle(cornerRadius:20))
                        }
                        Text(name).font(.caption)
                    }.frame(maxWidth:.infinity).padding(12)
                    TextField("Tên hiển thị",text:$name)
                    Picker("Theme",selection:$theme) { ForEach(PluginTheme.allCases,id:\.self) { Text($0.rawValue).tag($0) } }
                    Picker("Biểu tượng",selection:$icon) { ForEach(PluginIcon.allCases,id:\.self) { Label($0.rawValue,systemImage:$0.symbol).tag($0) } }
                    Picker("Bộ sưu tập",selection:$style) { ForEach(LauncherIconStyle.allCases) { Text($0.title).tag($0) } }
                    PhotosPicker(selection:$photo,matching:.images) { Label("Dùng ảnh cá nhân",systemImage:"photo") }
                    if customPNG != nil { Button("Dùng lại icon thiết kế") { customPNG = nil; photo = nil; refreshPreview() } }
                    Button { suggest() } label: { Label(designing ? "Đang đề xuất…" : "AI đề xuất kiểu icon",systemImage:"sparkles") }.disabled(designing)
                    Text("AI gửi tên plugin tới provider đã cấu hình để đề xuất theme/icon; không gửi ảnh cá nhân. Không phải tạo ảnh AI.").font(.caption).foregroundStyle(.secondary)
                }
                Section("Mở nhanh native") {
                    Button(store.quickPins.contains(flow.id) ? "Bỏ ghim" : "Ghim vào menu icon ViePN",systemImage:"pin") { store.toggleQuickPin(flow.id) }
                    Text("Nhấn giữ biểu tượng ViePN trên màn hình chính để chọn plugin. Tối đa 4 plugin ghim gần nhất, không cần cấu hình hoặc Apple Shortcuts.").font(.caption)
                }
            } else {
                Section("Chọn tối đa 20 plugin") {
                    ForEach(store.flows) { item in
                        Button { if selected.contains(item.id) { selected.remove(item.id) } else if selected.count < 20 { selected.insert(item.id) } } label: {
                            HStack { Label(item.name,systemImage:item.appearance?.icon.symbol ?? "bolt.fill"); Spacer(); Image(systemName:selected.contains(item.id) ? "checkmark.circle.fill" : "circle") }
                        }.buttonStyle(.plain)
                    }
                    Text("Mỗi icon dùng theme và biểu tượng mặc định của plugin.")
                }
            }
            Section("Web Clip — thử nghiệm") {
                Text("Xuất cấu hình .mobileconfig chỉ có biểu tượng có thể gỡ. Không đăng ký MDM, không cài chứng chỉ, VPN hoặc quyền quản lý. iOS có thể không mở được deep link từ Web Clip cài thủ công; chưa được kiểm thử thiết bị.").font(.caption).foregroundStyle(.secondary)
                Button("Tạo cấu hình Web Clip",systemImage:"plus.app") { createProfile() }.disabled(flow == nil && selected.isEmpty)
                if let exported {
                    ShareLink(item:exported) { Label("Chia sẻ cấu hình .mobileconfig",systemImage:"square.and.arrow.up") }
                    Button("Lưu vào Files",systemImage:"folder") { exporting = true }
                    Text("Nếu iOS không nhận file từ Files, gửi file cho chính bạn qua Mail hoặc tải từ trang HTTPS tin cậy bằng Safari. Sau khi tải, mở Cài đặt → Hồ sơ đã tải về (hoặc Cài đặt chung → VPN & Quản lý thiết bị), kiểm tra nội dung Web Clip rồi tự xác nhận cài. Có thể gỡ hồ sơ tại đây.").font(.caption)
                }
            }
            if let flow {
                Section("Phương án dự phòng") {
                    Button("Hướng dẫn Apple Phím tắt") { fallback = true }
                    ShareLink(item:WorkflowLaunchLink.url(for:flow.id).absoluteString) { Label("Chia sẻ deep link",systemImage:"link") }
                }
            }
            if !error.isEmpty { Section { Text(error).foregroundStyle(.orange) } }
        }.navigationTitle("Home Screen Studio").toolbar { ToolbarItem(placement:.confirmationAction) { Button("Đóng") { dismiss() } } }
        .onAppear { refreshPreview() }
        .onChange(of:theme) { _,_ in refreshPreview() }
        .onChange(of:icon) { _,_ in refreshPreview() }
        .onChange(of:style) { _,_ in refreshPreview() }
        .task(id:photo) {
            guard let photo else { return }
            do { guard let data = try await photo.loadTransferable(type:Data.self) else { throw FlowError.invalid("Không đọc được ảnh.") }; let png = try LauncherIconRenderer.photo(data); try Task.checkCancellation(); customPNG = png }
            catch is CancellationError {} catch { self.error = error.localizedDescription }
        }
        .sheet(isPresented:$fallback) { if let flow { HomeScreenSetup(flow:flow) } }
        .fileExporter(isPresented:$exporting,document:document,contentType:UTType(filenameExtension:"mobileconfig") ?? .xml,defaultFilename:"ViePN-HomeScreen.mobileconfig") { result in if case .failure(let failure) = result { error = failure.localizedDescription } }
        }
    }
    func refreshPreview() { do { previewPNG = try LauncherIconRenderer.render(theme:theme,icon:icon,style:style) } catch { self.error = error.localizedDescription } }
    func createProfile() {
        error = ""; exported = nil; document = nil
        do {
            let clips: [HomeScreenClip]
            if let flow {
                let png = try customPNG ?? LauncherIconRenderer.render(theme:theme,icon:icon,style:style)
                clips = [.init(workflowID:flow.id,label:name,iconPNG:png)]
            } else {
                clips = try store.flows.filter { selected.contains($0.id) }.map { f in
                    .init(workflowID:f.id,label:String(f.name.prefix(40)),iconPNG:try LauncherIconRenderer.render(theme:f.appearance?.theme ?? .midnight,icon:f.appearance?.icon ?? .bolt,style:.gradient))
                }
            }
            let data = try HomeScreenProfile.encode(clips)
            document = .init(data:data)
            let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ViePN-Launcher-" + UUID().uuidString,isDirectory:true)
            try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
            let url = dir.appendingPathComponent("ViePN-HomeScreen.mobileconfig")
            try data.write(to:url,options:[.atomic,.completeFileProtection]); exported = url
        } catch { self.error = error.localizedDescription }
    }
    func suggest() {
        guard let flow else { return }
        designing = true; error = ""
        let prompt = "Return ONLY JSON with theme (midnight/ocean/jade/rose/amber/violet) and icon (bolt/wallet/notebook/checklist/camera/chart/heart/sparkles). Suggest a visual style for plugin named: " + flow.name
        Task {
            defer { designing = false }
            do {
                let raw = try await AIService.processText(instruction:prompt,input:"",endpoint:endpoint,model:model,key:Vault.read(endpoint))
                struct Suggestion: Decodable { let theme: PluginTheme; let icon: PluginIcon }
                let suggestion = try JSONDecoder().decode(Suggestion.self,from:Data(raw.utf8))
                theme = suggestion.theme; icon = suggestion.icon; customPNG = nil; photo = nil; refreshPreview()
            } catch { self.error = error.localizedDescription }
        }
    }
}
