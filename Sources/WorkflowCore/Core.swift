import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public enum Action: String, Codable, CaseIterable, Sendable {
    case text, append, replace, uppercase, lowercase, trim, date, count, base64, decodeBase64, jsonValue, contains, clipboardRead, clipboardWrite, openURL, httpGet, showResult
    public var title: String {
        switch self {
        case .text: return "Văn bản"
        case .append: return "Nối văn bản"
        case .replace: return "Thay thế"
        case .uppercase: return "Chữ hoa"
        case .lowercase: return "Chữ thường"
        case .trim: return "Xóa khoảng trắng"
        case .date: return "Ngày giờ hiện tại"
        case .count: return "Đếm ký tự"
        case .base64: return "Mã hóa Base64"
        case .decodeBase64: return "Giải mã Base64"
        case .jsonValue: return "Đọc giá trị JSON"
        case .contains: return "Kiểm tra chứa văn bản"
        case .clipboardRead: return "Đọc clipboard"
        case .clipboardWrite: return "Sao chép clipboard"
        case .openURL: return "Mở liên kết HTTPS"
        case .httpGet: return "Tải dữ liệu HTTPS"
        case .showResult: return "Hiển thị kết quả"
        }
    }
    public var needsApproval: Bool { [.clipboardRead, .clipboardWrite, .openURL, .httpGet].contains(self) }
    public var parameterLabel: String? {
        switch self {
        case .text, .append: return "Nội dung"
        case .replace: return "Tìm văn bản"
        case .date: return "Định dạng ngày (tùy chọn)"
        case .jsonValue: return "Khóa JSON cấp đầu"
        case .contains: return "Từ cần tìm"
        case .openURL, .httpGet: return "URL HTTPS (hoặc {{input}})"
        default: return nil
        }
    }
}
public struct Step: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID = UUID()
    public var action: Action
    public var value: String = ""
    public var extra: String = ""
    public init(action: Action, value: String = "", extra: String = "") { self.action = action; self.value = value; self.extra = extra }
    enum CodingKeys: String, CodingKey { case id, action, value, extra }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        action = try c.decode(Action.self, forKey: .action)
        value = try c.decodeIfPresent(String.self, forKey: .value) ?? ""
        extra = try c.decodeIfPresent(String.self, forKey: .extra) ?? ""
    }
}
public struct Workflow: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID = UUID()
    public var name: String
    public var summary: String = ""
    public var steps: [Step]
    public var plugin: PluginMetadata? = nil
    public init(name: String, summary: String = "", steps: [Step]) { self.name = name; self.summary = summary; self.steps = steps }
    enum CodingKeys: String, CodingKey { case id, name, summary, steps, plugin }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try c.decode(String.self, forKey: .name)
        summary = try c.decodeIfPresent(String.self, forKey: .summary) ?? ""
        steps = try c.decode([Step].self, forKey: .steps)
        plugin = try c.decodeIfPresent(PluginMetadata.self, forKey: .plugin)
    }
    public func validate() throws {
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, name.count <= 120, summary.count <= 2000, (1...50).contains(steps.count), Set(steps.map(\.id)).count == steps.count else { throw FlowError.invalid("Tên hoặc số bước không hợp lệ (1–50).") }
        for step in steps {
            guard step.value.count <= 10000, step.extra.count <= 10000 else { throw FlowError.invalid("Tham số quá dài.") }
            if step.action == .replace && step.value.isEmpty { throw FlowError.invalid("Văn bản tìm kiếm không được để trống.") }
            if [.openURL, .httpGet].contains(step.action), !step.value.contains("{{input}}") { _ = try Engine.safeURL(step.value) }
        }
    }
}
public enum FlowError: LocalizedError {
    case invalid(String), denied, unsupported, tooLarge
    public var errorDescription: String? {
        switch self { case .invalid(let s): return s; case .denied: return "Hành động chưa được cho phép."; case .unsupported: return "Yêu cầu này chưa được hỗ trợ."; case .tooLarge: return "Dữ liệu vượt giới hạn 1 MB." }
    }
}
public struct Trace: Identifiable, Sendable {
    public let id = UUID(); public let action: Action; public let size: Int
}
public struct RunResult: Sendable { public let output: String; public let trace: [Trace] }
public struct Engine {
    public init() {}
    public static func safeURL(_ value: String) throws -> URL {
        guard let components = URLComponents(string: value), components.scheme?.lowercased() == "https", let host = components.host, !host.isEmpty, components.user == nil, components.password == nil, let url = components.url else { throw FlowError.invalid("Chỉ cho phép URL HTTPS hợp lệ, không chứa thông tin đăng nhập.") }
        return url
    }
    public func run(_ workflow: Workflow, input: String = "", effect: (Action, String, String) async throws -> String) async throws -> RunResult {
        try workflow.validate(); var current = input; var trace: [Trace] = []
        guard input.utf8.count <= 1_000_000 else { throw FlowError.tooLarge }
        for step in workflow.steps {
            try Task.checkCancellation()
            let value = step.value.replacingOccurrences(of: "{{input}}", with: current)
            let extra = step.extra.replacingOccurrences(of: "{{input}}", with: current)
            switch step.action {
            case .text: current = value
            case .append: current += value
            case .replace: guard !value.isEmpty else { throw FlowError.invalid("Chuỗi tìm kiếm trống.") }; current = current.replacingOccurrences(of: value, with: extra)
            case .uppercase: current = current.uppercased()
            case .lowercase: current = current.lowercased()
            case .trim: current = current.trimmingCharacters(in: .whitespacesAndNewlines)
            case .date: let formatter = DateFormatter(); formatter.locale = Locale(identifier: "vi_VN"); formatter.dateFormat = value.isEmpty ? "dd/MM/yyyy HH:mm" : value; current = formatter.string(from: Date())
            case .count: current = String(current.count)
            case .base64: current = Data(current.utf8).base64EncodedString()
            case .decodeBase64: guard let data = Data(base64Encoded: current), let text = String(data: data, encoding: .utf8) else { throw FlowError.invalid("Base64 UTF-8 không hợp lệ.") }; current = text
            case .jsonValue:
                guard let obj = try JSONSerialization.jsonObject(with: Data(current.utf8)) as? [String: Any], let found = obj[value] else { throw FlowError.invalid("Không tìm thấy khóa JSON: \(value)") }
                if let text = found as? String { current = text } else { current = String(decoding: try JSONSerialization.data(withJSONObject: found, options: [.fragmentsAllowed, .sortedKeys]), as: UTF8.self) }
            case .contains: current = current.localizedCaseInsensitiveContains(value) ? "true" : "false"
            case .clipboardRead, .clipboardWrite, .openURL, .httpGet:
                if [.openURL, .httpGet].contains(step.action) { _ = try Self.safeURL(value) }
                current = try await effect(step.action, value, current)
            case .showResult: break
            }
            guard current.utf8.count <= 1_000_000 else { throw FlowError.tooLarge }
            trace.append(Trace(action: step.action, size: current.utf8.count))
        }
        return RunResult(output: current, trace: trace)
    }
}
public enum Templates {
    public static var all: [Workflow] { [
        Workflow(name: "Làm sạch văn bản", summary: "Xóa khoảng trắng rồi sao chép.", steps: [.init(action: .trim), .init(action: .clipboardWrite)]),
        Workflow(name: "Đếm ký tự", summary: "Đếm ký tự của nội dung nhập.", steps: [.init(action: .count), .init(action: .showResult)]),
        Workflow(name: "Ngày giờ Việt Nam", summary: "Ngày giờ theo múi giờ thiết bị, định dạng tiếng Việt.", steps: [.init(action: .date), .init(action: .showResult)]),
        Workflow(name: "Mã hóa Base64", summary: "Chuyển văn bản sang Base64.", steps: [.init(action: .base64), .init(action: .showResult)]),
        Workflow(name: "Đọc API JSON", summary: "Nhập URL HTTPS trả về JSON.", steps: [.init(action: .httpGet, value: "{{input}}"), .init(action: .showResult)])
    ] }
}
public enum AIParser {
    public static func parse(_ text: String) throws -> Workflow {
        var raw = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if raw.hasPrefix("```"), raw.hasSuffix("```"), let newline = raw.firstIndex(of: "\n") { raw = String(raw[raw.index(after: newline)...].dropLast(3)).trimmingCharacters(in: .whitespacesAndNewlines) }
        guard raw.utf8.count <= 200_000 else { throw FlowError.tooLarge }
        var flow = try JSONDecoder().decode(Workflow.self, from: Data(raw.utf8))
        flow.id = UUID(); flow.plugin = nil; flow.steps = flow.steps.map { Step(action: $0.action, value: $0.value, extra: $0.extra) }
        try flow.validate(); return flow
    }
    public static var instruction: String { """
    You generate executable workflows for a Vietnamese iOS app. Return ONLY JSON: {"name":"...","summary":"...","steps":[{"action":"text","value":"...","extra":""}]}. Supported action names: \(Action.allCases.map(\.rawValue).joined(separator: ", ")). Each step consumes previous output (initially user input). text replaces it; append adds value; replace finds value and substitutes extra; date uses optional format; jsonValue uses top-level key value; contains uses value; httpGet/openURL require HTTPS URL in value; clipboardWrite copies current output; clipboardRead replaces it; showResult leaves output unchanged. {{input}} substitutes previous output in parameters. Never invent actions, URLs, credentials, or data. If request cannot be implemented with these actions, return {"error":"Vietnamese explanation"}, never pretend. No executable code, no secret extraction. Do not execute anything. Max 50 steps. Use Vietnamese names and summary.
    """ }
}


public struct PluginMetadata: Codable, Equatable, Sendable {
    public let id: UUID
    public let revision: Int
    public let author: String
    public init(id: UUID, revision: Int, author: String) { self.id = id; self.revision = revision; self.author = author }
}
public struct PluginPackage: Codable, Identifiable, Sendable {
    public static let formatID = "com.viepn.automation.plugin"
    public static let maximumBytes = 2_000_000
    public let format: String
    public let schemaVersion: Int
    public let pluginID: UUID
    public let revision: Int
    public let author: String
    public let workflow: Workflow
    public var id: UUID { pluginID }
    public var permissions: [Action] { Action.allCases.filter { a in a.needsApproval && workflow.steps.contains { $0.action == a } } }
    public init(workflow: Workflow, author: String = "", revision: Int = 1) {
        format = Self.formatID; schemaVersion = 1; pluginID = workflow.plugin?.id ?? workflow.id
        self.revision = workflow.plugin?.revision ?? revision; self.author = workflow.plugin?.author ?? author
        var content = workflow; content.plugin = nil; self.workflow = content
    }
    public func validate() throws {
        guard format == Self.formatID, schemaVersion == 1 else { throw FlowError.invalid("Định dạng hoặc phiên bản schema plugin chưa được hỗ trợ.") }
        guard (1...1_000_000).contains(revision), author.count <= 120, workflow.plugin == nil else { throw FlowError.invalid("Metadata plugin không hợp lệ.") }
        try workflow.validate()
    }
    public static func decode(_ data: Data) throws -> Self {
        guard data.count <= maximumBytes else { throw FlowError.tooLarge }
        let package = try JSONDecoder().decode(Self.self, from: data); try package.validate(); return package
    }
    public func encode() throws -> Data {
        try validate(); let encoder = JSONEncoder(); encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        let data = try encoder.encode(self); guard data.count <= Self.maximumBytes else { throw FlowError.tooLarge }; return data
    }
    public func install(into existing: [Workflow]) throws -> [Workflow] {
        try validate()
        let matches = existing.filter { $0.plugin?.id == pluginID || $0.id == pluginID }
        guard matches.count <= 1 else { throw FlowError.invalid("Trùng ID plugin trong thư viện.") }
        if let old = matches.first, let meta = old.plugin, meta.id != pluginID || meta.revision > revision { throw FlowError.invalid("Không thể ghi đè plugin khác hoặc hạ phiên bản.") }
        var installed = workflow; installed.id = matches.first?.id ?? UUID(); installed.plugin = .init(id: pluginID, revision: revision, author: author)
        installed.steps = installed.steps.map { Step(action: $0.action, value: $0.value, extra: $0.extra) }
        var result = existing
        if let old = matches.first, let index = result.firstIndex(where: { $0.id == old.id }) { result[index] = installed } else { result.insert(installed, at: 0) }
        return result
    }
    public static var aiInstruction: String { """
    Tạo file UTF-8 JSON tên <ten>.viepnplugin, KHÔNG markdown, theo schema 1:
    {"format":"com.viepn.automation.plugin","schemaVersion":1,"pluginID":"<UUID mới hợp lệ>","revision":1,"author":"AI","workflow":{"name":"Tên tiếng Việt","summary":"Mô tả","steps":[{"action":"trim"},{"action":"uppercase"},{"action":"showResult"}]}}
    Giữ pluginID khi cập nhật và tăng revision. Không đặt plugin metadata bên trong workflow. Không đưa API key, mật khẩu, mã thực thi vào file. Chỉ sử dụng hành động được hỗ trợ. Nếu yêu cầu không hỗ trợ, giải thích thay vì xuất file giả.
    Hành động: \(Action.allCases.map(\.rawValue).joined(separator: ", ")). Mỗi bước nhận kết quả của bước trước. value là tham số chính; extra là văn bản thay thế cho replace. text thay đầu ra, append nối, date nhận định dạng, jsonValue nhận khóa cấp đầu, contains nhận từ tìm kiếm, httpGet/openURL nhận URL HTTPS, clipboardRead đọc, clipboardWrite ghi, showResult giữ kết quả. {{input}} chèn đầu ra trước vào tham số. Tối đa 50 bước, mỗi tham số tối đa 10000 ký tự. Không tự thực thi.
    """ }
}
