import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public enum Action: String, Codable, CaseIterable, Sendable {
    case text, append, replace, uppercase, lowercase, trim, date, count, base64, decodeBase64, jsonValue, contains, clipboardRead, clipboardWrite, openURL, httpGet, showResult
    case prepend, titlecase, removeDiacritics, normalizeWhitespace, wordCount, lineCount, reverseText, uniqueLines, sortLines, urlEncode, urlDecode, jsonPretty, jsonPath, splitJoin, addNumber, multiplyNumber, roundNumber, repeatText, setVariable, getVariable, ifContainsSkip, ifEqualsSkip, uuid
    case fileReadText, fileInfo, fileWriteText, fileRenameCopy, photoResize, photoCropSquare, photoWatermark, photoConvert, photoOCR, photoMetadata, videoThumbnail, videoAudio, videoTrim, aiText, callPlugin, jumpForward, mapLines
    case dbAppend, dbList, dbCount, dbSum, dbLatest
    case notificationReceived, notificationBody, regexMatch, regexReplace, speakText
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
        case .prepend: return "Thêm đầu văn bản"
        case .titlecase: return "Viết hoa đầu từ"
        case .removeDiacritics: return "Bỏ dấu tiếng Việt"
        case .normalizeWhitespace: return "Chuẩn hóa khoảng trắng"
        case .wordCount: return "Đếm từ"
        case .lineCount: return "Đếm dòng"
        case .reverseText: return "Đảo văn bản"
        case .uniqueLines: return "Xóa dòng trùng"
        case .sortLines: return "Sắp xếp dòng"
        case .urlEncode: return "Mã hóa URL"
        case .urlDecode: return "Giải mã URL"
        case .jsonPretty: return "Định dạng JSON"
        case .jsonPath: return "Đọc đường dẫn JSON"
        case .splitJoin: return "Đổi dấu phân cách"
        case .addNumber: return "Cộng số"
        case .multiplyNumber: return "Nhân số"
        case .roundNumber: return "Làm tròn"
        case .repeatText: return "Lặp văn bản"
        case .setVariable: return "Lưu biến"
        case .getVariable: return "Đọc biến"
        case .ifContainsSkip: return "Nếu chứa văn bản"
        case .ifEqualsSkip: return "Nếu bằng văn bản"
        case .uuid: return "Tạo UUID"
        case .fileReadText: return "Đọc tệp văn bản"
        case .fileInfo: return "Thông tin tệp"
        case .fileWriteText: return "Tạo tệp văn bản"
        case .fileRenameCopy: return "Đổi tên bản sao"
        case .photoResize: return "Đổi kích thước ảnh"
        case .photoCropSquare: return "Cắt ảnh vuông"
        case .photoWatermark: return "Đóng dấu ảnh"
        case .photoConvert: return "Chuyển đổi ảnh"
        case .photoOCR: return "Nhận dạng chữ trong ảnh"
        case .photoMetadata: return "Thông tin ảnh"
        case .videoThumbnail: return "Ảnh đại diện video"
        case .videoAudio: return "Trích âm thanh"
        case .videoTrim: return "Cắt video"
        case .aiText: return "Xử lý văn bản bằng AI"
        case .callPlugin: return "Gọi plugin khác"
        case .jumpForward: return "Bỏ qua bước"
        case .mapLines: return "Xử lý từng dòng"
        case .dbAppend: return "Lưu bản ghi"
        case .dbList: return "Đọc bản ghi"
        case .dbCount: return "Đếm bản ghi"
        case .dbSum: return "Tổng giá trị"
        case .dbLatest: return "Bản ghi mới nhất"
        case .notificationReceived: return "Nhận sự kiện thông báo"
        case .notificationBody: return "Nội dung thông báo"
        case .regexMatch: return "Trích xuất Regex"
        case .regexReplace: return "Thay thế Regex"
        case .speakText: return "Đọc văn bản"
        }
    }
    public var needsApproval: Bool { [.clipboardRead, .clipboardWrite, .openURL, .httpGet, .fileReadText, .fileInfo, .fileWriteText, .fileRenameCopy, .photoResize, .photoCropSquare, .photoWatermark, .photoConvert, .photoOCR, .photoMetadata, .videoThumbnail, .videoAudio, .videoTrim, .aiText, .callPlugin, .dbAppend, .dbList, .dbCount, .dbSum, .dbLatest, .speakText].contains(self) }
    public var usesNotification: Bool { [.notificationReceived, .notificationBody].contains(self) }
    public var usesDatabase: Bool { [.dbAppend, .dbList, .dbCount, .dbSum, .dbLatest].contains(self) }
    public var usesFile: Bool { [.fileReadText, .fileInfo, .fileRenameCopy, .photoResize, .photoCropSquare, .photoWatermark, .photoConvert, .photoOCR, .photoMetadata, .videoThumbnail, .videoAudio, .videoTrim].contains(self) }
    public var makesFile: Bool { [.fileWriteText, .fileRenameCopy, .photoResize, .photoCropSquare, .photoWatermark, .photoConvert, .videoThumbnail, .videoAudio, .videoTrim].contains(self) }
    public var parameterLabel: String? {
        switch self {
        case .text, .append: return "Nội dung"
        case .replace: return "Tìm văn bản"
        case .date: return "Định dạng ngày (tùy chọn)"
        case .jsonValue: return "Khóa JSON cấp đầu"
        case .contains: return "Từ cần tìm"
        case .openURL, .httpGet: return "URL HTTPS (hoặc {{input}})"
        case .prepend: return "Văn bản"
        case .jsonPath: return "Đường dẫn user.name hoặc items.0"
        case .splitJoin: return "Dấu phân cách cũ"
        case .addNumber: return "Số cộng"
        case .multiplyNumber: return "Hệ số"
        case .roundNumber: return "Số chữ số (0–8)"
        case .repeatText: return "Số lần (0–100)"
        case .setVariable: return "Tên biến"
        case .getVariable: return "Tên biến"
        case .ifContainsSkip: return "Chuỗi cần chứa"
        case .ifEqualsSkip: return "Giá trị so sánh"
        case .fileWriteText: return "Tên tệp, ví dụ note.txt"
        case .fileRenameCopy: return "Tên tệp mới"
        case .photoResize: return "Chiều dài cạnh lớn nhất (64–4096)"
        case .photoWatermark: return "Nội dung dấu"
        case .photoConvert: return "jpeg hoặc png"
        case .videoThumbnail: return "Thời điểm giây (0 trở lên)"
        case .videoTrim: return "Giây bắt đầu"
        case .aiText: return "Chỉ dẫn AI"
        case .callPlugin: return "UUID plugin"
        case .jumpForward: return "Số bước bỏ qua"
        case .mapLines: return "trim, uppercase, lowercase hoặc removeEmpty"
        case .dbAppend: return "Tên bộ sưu tập"
        case .dbList: return "Tên bộ sưu tập"
        case .dbCount: return "Tên bộ sưu tập"
        case .dbSum: return "Tên bộ sưu tập"
        case .dbLatest: return "Tên bộ sưu tập"
        case .regexMatch, .regexReplace: return "Mẫu Regex giới hạn"
        case .speakText: return "Ngôn ngữ (mặc định vi-VN)"
        default: return nil
        }
    }
    public var extraLabel: String? {
        switch self {
        case .replace: return "Thay bằng"
        case .splitJoin: return "Dấu phân cách mới"
        case .videoTrim: return "Giây kết thúc"
        case .dbSum: return "Key trường số"
        case .regexMatch: return "Nhóm bắt (0–9, mặc định 0)"
        case .regexReplace: return "Chuỗi thay thế literal"
        case .ifContainsSkip, .ifEqualsSkip: return "Số bước bỏ qua khi sai"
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
public enum FieldKind: String, Codable, CaseIterable, Sendable { case text, multiline, number, toggle, choice }
public struct FormField: Codable, Identifiable, Equatable, Sendable {
    public var key: String
    public var label: String
    public var kind: FieldKind
    public var defaultValue: String?
    public var options: [String]?
    public var required: Bool?
    public var id: String { key }
    public init(key: String, label: String, kind: FieldKind = .text, defaultValue: String? = nil, options: [String]? = nil, required: Bool? = nil) {
        self.key = key; self.label = label; self.kind = kind; self.defaultValue = defaultValue; self.options = options; self.required = required
    }
    public func validate() throws {
        guard Engine.validVariable(key), !label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, label.count <= 80, (defaultValue?.count ?? 0) <= 2000 else { throw FlowError.invalid("Trường biểu mẫu không hợp lệ.") }
        if kind == .choice {
            guard let options, (1...20).contains(options.count), Set(options).count == options.count, options.allSatisfy({ !$0.isEmpty && $0.count <= 80 }), defaultValue.map({ options.contains($0) }) ?? true else { throw FlowError.invalid("Danh sách lựa chọn không hợp lệ.") }
        } else if options != nil { throw FlowError.invalid("Chỉ trường choice có options.") }
        if let defaultValue, !defaultValue.isEmpty { try validateValue(defaultValue) }
    }
    public func validateValue(_ value: String) throws {
        guard value.utf8.count <= 20_000 else { throw FlowError.tooLarge }
        if required == true && value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { throw FlowError.invalid("Thiếu trường \(label).") }
        if value.isEmpty && required != true { return }
        switch kind {
        case .number: _ = try Engine.number(value)
        case .toggle: guard ["true","false"].contains(value) else { throw FlowError.invalid("Giá trị bật/tắt không hợp lệ.") }
        case .choice: guard options?.contains(value) == true else { throw FlowError.invalid("Lựa chọn không hợp lệ.") }
        default: break
        }
    }
}
public struct PluginForm: Codable, Equatable, Sendable {
    public var title: String
    public var buttonTitle: String?
    public var fields: [FormField]
    public init(title: String, buttonTitle: String? = nil, fields: [FormField]) { self.title = title; self.buttonTitle = buttonTitle; self.fields = fields }
    public func validate() throws {
        guard !title.isEmpty, title.count <= 100, (buttonTitle?.count ?? 0) <= 40, (1...12).contains(fields.count), Set(fields.map(\.key)).count == fields.count else { throw FlowError.invalid("Biểu mẫu không hợp lệ.") }
        for field in fields { try field.validate() }
    }
    public func initialValues() -> [String: String] {
        Dictionary(uniqueKeysWithValues: fields.map { ($0.key, $0.defaultValue ?? ($0.kind == .toggle ? "false" : ($0.kind == .choice ? ($0.options?.first ?? "") : ""))) })
    }
    public func encodeInput(_ values: [String: String]) throws -> String {
        try validate(); var output: [String: String] = [:]
        for field in fields { let value = values[field.key] ?? ""; try field.validateValue(value); output[field.key] = value }
        return String(decoding: try JSONSerialization.data(withJSONObject: output, options: [.sortedKeys]), as: UTF8.self)
    }
}
public enum PluginTheme: String, Codable, CaseIterable, Sendable { case midnight, ocean, jade, rose, amber, violet }
public enum PluginIcon: String, Codable, CaseIterable, Sendable { case bolt, wallet, notebook, checklist, camera, chart, heart, sparkles }
public struct PluginDashboard: Codable, Equatable, Sendable {
    public var collection: String
    public var amountField: String?
    public var amountLabel: String?
    public init(collection: String, amountField: String? = nil, amountLabel: String? = nil) { self.collection = collection; self.amountField = amountField; self.amountLabel = amountLabel }
    public func validate() throws {
        guard Engine.validVariable(collection), amountField.map(Engine.validVariable) ?? true, (amountLabel?.count ?? 0) <= 40 else { throw FlowError.invalid("Dashboard không hợp lệ.") }
    }
}
public struct PluginAppearance: Codable, Equatable, Sendable {
    public var theme: PluginTheme
    public var icon: PluginIcon
    public var subtitle: String?
    public var dashboard: PluginDashboard?
    public init(theme: PluginTheme = .midnight, icon: PluginIcon = .bolt, subtitle: String? = nil, dashboard: PluginDashboard? = nil) {
        self.theme = theme; self.icon = icon; self.subtitle = subtitle; self.dashboard = dashboard
    }
    public func validate() throws {
        guard (subtitle?.count ?? 0) <= 180 else { throw FlowError.invalid("Tiêu đề phụ quá dài.") }; try dashboard?.validate()
    }
}
public struct PluginRecord: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public let createdAt: String
    public let fields: [String: String]
    public init(fields: [String: String], id: UUID = UUID(), createdAt: String = ISO8601DateFormatter().string(from: Date())) { self.id = id; self.createdAt = createdAt; self.fields = fields }
}
public struct PluginDatabase: Codable, Equatable, Sendable {
    public static let maxRecords = 500
    public static let maxCollections = 16
    public static let maxBytes = 800_000
    public private(set) var collections: [String: [PluginRecord]] = [:]
    public init() {}
    public func records(_ collection: String) -> [PluginRecord] { collections[collection] ?? [] }
    public func validate() throws {
        guard collections.count <= Self.maxCollections else { throw FlowError.invalid("Tối đa 16 bộ sưu tập.") }
        var total = 0
        for (name, records) in collections {
            guard Engine.validVariable(name), Set(records.map(\.id)).count == records.count else { throw FlowError.invalid("Bộ sưu tập không hợp lệ.") }
            total += records.count
            for record in records {
                guard (1...32).contains(record.fields.count), record.fields.allSatisfy({ Engine.validVariable($0.key) && $0.value.utf8.count <= 8000 }), record.createdAt.utf8.count <= 64 else { throw FlowError.invalid("Bản ghi không hợp lệ.") }
            }
        }
        guard total <= Self.maxRecords, try JSONEncoder().encode(self).count <= Self.maxBytes else { throw FlowError.invalid("Kho plugin vượt giới hạn 500 bản ghi hoặc 800 KB.") }
    }
    public mutating func append(collection: String, input: String) throws {
        guard Engine.validVariable(collection), input.utf8.count <= 64_000 else { throw FlowError.invalid("Tên bộ sưu tập hoặc dữ liệu không hợp lệ.") }
        let fields = try JSONDecoder().decode([String:String].self, from: Data(input.utf8))
        var candidate = self
        candidate.collections[collection, default: []].append(PluginRecord(fields: fields))
        try candidate.validate(); self = candidate
    }
    public mutating func remove(collection: String, id: UUID) {
        collections[collection]?.removeAll { $0.id == id }
        if collections[collection]?.isEmpty == true { collections.removeValue(forKey: collection) }
    }
    public func sum(collection: String, field: String) throws -> Double {
        guard Engine.validVariable(field) else { throw FlowError.invalid("Key trường số không hợp lệ.") }
        var total = 0.0
        for record in records(collection) {
            guard let value = record.fields[field] else { continue }
            total += try Engine.number(value)
            guard total.isFinite else { throw FlowError.invalid("Tổng số vượt giới hạn.") }
        }
        return total
    }
    public func jsonRecords(_ collection: String) throws -> String {
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        return String(decoding: try encoder.encode(records(collection)), as: UTF8.self)
    }
    public func latest(_ collection: String) throws -> String {
        guard let record = records(collection).last else { throw FlowError.invalid("Chưa có bản ghi.") }
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        return String(decoding: try encoder.encode(record.fields), as: UTF8.self)
    }
}
public struct Workflow: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID = UUID()
    public var name: String
    public var summary: String = ""
    public var steps: [Step]
    public var plugin: PluginMetadata? = nil
    public var form: PluginForm? = nil
    public var appearance: PluginAppearance? = nil
    public init(name: String, summary: String = "", steps: [Step]) { self.name = name; self.summary = summary; self.steps = steps }
    enum CodingKeys: String, CodingKey { case id, name, summary, steps, plugin, form, appearance }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try c.decode(String.self, forKey: .name)
        summary = try c.decodeIfPresent(String.self, forKey: .summary) ?? ""
        steps = try c.decode([Step].self, forKey: .steps)
        plugin = try c.decodeIfPresent(PluginMetadata.self, forKey: .plugin)
        form = try c.decodeIfPresent(PluginForm.self, forKey: .form)
        appearance = try c.decodeIfPresent(PluginAppearance.self, forKey: .appearance)
    }
    public func validate() throws {
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, name.count <= 120, summary.count <= 2000, (1...50).contains(steps.count), Set(steps.map(\.id)).count == steps.count else { throw FlowError.invalid("Tên hoặc số bước không hợp lệ (1–50).") }
        try form?.validate(); try appearance?.validate()
        for (index, step) in steps.enumerated() {
            guard step.value.count <= 10000, step.extra.count <= 10000 else { throw FlowError.invalid("Tham số quá dài.") }
            if step.action == .replace && step.value.isEmpty { throw FlowError.invalid("Văn bản tìm kiếm không được để trống.") }
            if [.openURL, .httpGet].contains(step.action), !step.value.contains("{{input}}"), !step.value.contains("{{var:") { _ = try Engine.safeURL(step.value) }
            if [.setVariable, .getVariable].contains(step.action), !Engine.validVariable(step.value) { throw FlowError.invalid("Bước \(index + 1): tên biến không hợp lệ.") }
            if [.ifContainsSkip, .ifEqualsSkip].contains(step.action) {
                guard let n = Int(step.extra), (1...49).contains(n), n <= steps.count - index - 1 else { throw FlowError.invalid("Bước \(index + 1): số bước bỏ qua không hợp lệ.") }
            }
            if step.action == .jumpForward {
                guard let n = Int(step.value), (1...49).contains(n), n <= steps.count - index - 1 else { throw FlowError.invalid("Bước \(index + 1): số bước nhảy không hợp lệ.") }
            }
            if step.action == .mapLines && !["trim","uppercase","lowercase","removeEmpty"].contains(step.value) { throw FlowError.invalid("mapLines không hỗ trợ thao tác này.") }
            if [.regexMatch, .regexReplace].contains(step.action) {
                _ = try SafeRegex.compile(step.value)
                if step.action == .regexMatch { _ = try SafeRegex.group(step.extra) }
            }
            if step.action == .speakText && !["","vi-VN","en-US"].contains(step.value) { throw FlowError.invalid("Chỉ hỗ trợ vi-VN hoặc en-US.") }
            if step.action.usesDatabase && (!Engine.validVariable(step.value) || (step.action == .dbSum && !Engine.validVariable(step.extra))) { throw FlowError.invalid("Tên bộ sưu tập hoặc key trường số không hợp lệ.") }
            if step.action == .callPlugin && UUID(uuidString: step.value) == nil { throw FlowError.invalid("UUID plugin không hợp lệ.") }
            if step.action == .splitJoin && step.value.isEmpty { throw FlowError.invalid("Dấu phân cách không được rỗng.") }
            if step.action == .repeatText && !step.value.contains("{{") { _ = try Engine.boundedInteger(step.value, max: 100) }
            if step.action == .roundNumber && !step.value.contains("{{") { _ = try Engine.boundedInteger(step.value, max: 8) }
        }
    }
}
public enum FlowError: LocalizedError {
    case invalid(String), denied, unsupported, tooLarge, stepFailed(Int, String)
    public var errorDescription: String? {
        switch self { case .invalid(let s): return s; case .denied: return "Hành động chưa được cho phép."; case .unsupported: return "Yêu cầu này chưa được hỗ trợ."; case .tooLarge: return "Dữ liệu vượt giới hạn 1 MB."; case .stepFailed(let index, let message): return "Bước \(index): \(message)" }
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
    public static func validVariable(_ name: String) -> Bool {
        !name.isEmpty && name.utf8.count <= 32 && name.utf8.allSatisfy { (65...90).contains($0) || (97...122).contains($0) || (48...57).contains($0) || $0 == 95 }
    }
    static func boundedInteger(_ value: String, max: Int) throws -> Int {
        guard let n = Int(value), (0...max).contains(n) else { throw FlowError.invalid("Cần số nguyên trong khoảng 0–\(max).") }; return n
    }
    static func expand(_ template: String, input: String, variables: [String: String]) throws -> String {
        var rest = template[...]; var output = ""; var size = 0
        func append(_ part: String) throws { size += part.utf8.count; guard size <= 1_000_000 else { throw FlowError.tooLarge }; output += part }
        while let start = rest.range(of: "{{") {
            try append(String(rest[..<start.lowerBound]))
            guard let end = rest[start.upperBound...].range(of: "}}") else { try append(String(rest[start.lowerBound...])); return output }
            let key = String(rest[start.upperBound..<end.lowerBound])
            if key == "input" { try append(input) }
            else if key.hasPrefix("var:") {
                let name = String(key.dropFirst(4))
                guard let value = variables[name] else { throw FlowError.invalid("Biến chưa được lưu: \(name)") }
                try append(value)
            } else { try append(String(rest[start.lowerBound..<end.upperBound])) }
            rest = rest[end.upperBound...]
        }
        try append(String(rest)); return output
    }
    static func number(_ value: String) throws -> Double {
        guard let n = Double(value.trimmingCharacters(in: .whitespacesAndNewlines)), n.isFinite else { throw FlowError.invalid("Dữ liệu không phải số hữu hạn.") }; return n
    }
    static func numberOutput(_ number: Double) throws -> String {
        guard number.isFinite else { throw FlowError.invalid("Kết quả số vượt giới hạn.") }; return String(number)
    }
    static func jsonString(_ value: Any, pretty: Bool = false) throws -> String {
        if let value = value as? String, !pretty { return value }
        let options: JSONSerialization.WritingOptions = pretty ? [.fragmentsAllowed, .prettyPrinted, .sortedKeys] : [.fragmentsAllowed, .sortedKeys]
        return String(decoding: try JSONSerialization.data(withJSONObject: value, options: options), as: UTF8.self)
    }
    static func replaceBounded(_ text: String, search: String, replacement: String) throws -> String {
        guard !search.isEmpty else { throw FlowError.invalid("Dấu phân cách rỗng.") }
        let parts = text.components(separatedBy: search)
        let total = parts.reduce(0) { $0 + $1.utf8.count } + max(0, parts.count - 1) * replacement.utf8.count
        guard total <= 1_000_000 else { throw FlowError.tooLarge }; return parts.joined(separator: replacement)
    }
    public func run(_ workflow: Workflow, input: String = "", notification: String? = nil, effect: (Action, String, String) async throws -> String) async throws -> RunResult {
        try workflow.validate(); var current = input; var trace: [Trace] = []; var variables: [String: String] = [:]; var skip = 0
        guard input.utf8.count <= 1_000_000, (notification?.utf8.count ?? 0) <= 8192 else { throw FlowError.tooLarge }
        for (index, step) in workflow.steps.enumerated() {
            try Task.checkCancellation()
            if skip > 0 { skip -= 1; continue }
            do {
            let value = [.regexMatch, .regexReplace].contains(step.action) ? step.value : try Self.expand(step.value, input: current, variables: variables)
            let extra = try Self.expand(step.extra, input: current, variables: variables)
            switch step.action {
            case .text: current = value
            case .append: current += value
            case .replace: guard !value.isEmpty else { throw FlowError.invalid("Chuỗi tìm kiếm trống.") }; current = try Self.replaceBounded(current, search: value, replacement: extra)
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
            case .clipboardRead, .clipboardWrite, .openURL, .httpGet, .fileReadText, .fileInfo, .fileWriteText, .fileRenameCopy, .photoResize, .photoCropSquare, .photoWatermark, .photoConvert, .photoOCR, .photoMetadata, .videoThumbnail, .videoAudio, .videoTrim, .aiText, .callPlugin, .dbAppend, .dbList, .dbCount, .dbSum, .dbLatest, .speakText:
                if [.openURL, .httpGet].contains(step.action) { _ = try Self.safeURL(value) }
                if step.action == .videoTrim || step.action == .dbSum {
                    let range = String(decoding: try JSONEncoder().encode([value, extra]), as: UTF8.self)
                    current = try await effect(step.action, range, current)
                } else { current = try await effect(step.action, value, current) }
            case .notificationReceived:
                guard let body = notification, !body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw FlowError.invalid("Chưa có nội dung từ Phím tắt hoặc nhập thử.") }
            case .notificationBody:
                guard let body = notification, !body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw FlowError.invalid("Không có nội dung thông báo.") }; current = body
            case .regexMatch: current = try SafeRegex.match(value, in: current, group: try SafeRegex.group(extra))
            case .regexReplace: current = try SafeRegex.replace(value, in: current, with: extra)
            case .showResult: break
            case .prepend: current = value + current
            case .titlecase: current = current.capitalized(with: Locale(identifier: "vi_VN"))
            case .removeDiacritics: current = current.folding(options: .diacriticInsensitive, locale: Locale(identifier: "vi_VN")).replacingOccurrences(of: "đ", with: "d").replacingOccurrences(of: "Đ", with: "D")
            case .normalizeWhitespace: current = current.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
            case .wordCount: current = String(current.split(whereSeparator: { $0.isWhitespace }).count)
            case .lineCount: current = current.isEmpty ? "0" : String(current.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: .newlines).count)
            case .reverseText: current = String(current.reversed())
            case .uniqueLines: var seen = Set<String>(); current = current.components(separatedBy: "\n").filter { seen.insert($0).inserted }.joined(separator: "\n")
            case .sortLines: current = current.components(separatedBy: "\n").sorted().joined(separator: "\n")
            case .urlEncode: current = current.addingPercentEncoding(withAllowedCharacters: CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")) ?? current
            case .urlDecode: guard let decoded = current.removingPercentEncoding else { throw FlowError.invalid("URL encoding không hợp lệ.") }; current = decoded
            case .jsonPretty: current = try Self.jsonString(JSONSerialization.jsonObject(with: Data(current.utf8), options: [.fragmentsAllowed]), pretty: true)
            case .jsonPath:
                var obj = try JSONSerialization.jsonObject(with: Data(current.utf8), options: [.fragmentsAllowed])
                let parts = value.split(separator: ".", omittingEmptySubsequences: false)
                guard !value.isEmpty, parts.count <= 32 else { throw FlowError.invalid("Đường dẫn JSON không hợp lệ.") }
                for part in parts {
                    if let dict = obj as? [String: Any], let child = dict[String(part)] { obj = child }
                    else if let array = obj as? [Any], let i = Int(part), array.indices.contains(i) { obj = array[i] }
                    else { throw FlowError.invalid("Không tìm thấy JSON path: \(value)") }
                }
                current = try Self.jsonString(obj)
            case .splitJoin: current = try Self.replaceBounded(current, search: value, replacement: extra)
            case .addNumber: current = try Self.numberOutput(Self.number(current) + Self.number(value))
            case .multiplyNumber: current = try Self.numberOutput(Self.number(current) * Self.number(value))
            case .roundNumber:
                let decimals = try Self.boundedInteger(value, max: 8); let factor = pow(10.0, Double(decimals))
                current = try Self.numberOutput((Self.number(current) * factor).rounded() / factor)
            case .repeatText:
                let times = try Self.boundedInteger(value, max: 100)
                guard current.utf8.count * times <= 1_000_000 else { throw FlowError.tooLarge }
                current = String(repeating: current, count: times)
            case .setVariable:
                let total = variables.filter { $0.key != value }.values.reduce(0) { $0 + $1.utf8.count } + current.utf8.count
                guard total <= 1_000_000 else { throw FlowError.tooLarge }; variables[value] = current
            case .getVariable:
                guard let saved = variables[value] else { throw FlowError.invalid("Biến chưa được lưu: \(value)") }; current = saved
            case .ifContainsSkip: if !current.localizedCaseInsensitiveContains(value) { skip = Int(extra) ?? 0 }
            case .ifEqualsSkip: if current != value { skip = Int(extra) ?? 0 }
            case .uuid: current = UUID().uuidString.lowercased()
            case .jumpForward: skip = Int(value) ?? 0
            case .mapLines:
                let lines = current.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
                guard lines.count <= 1000 else { throw FlowError.invalid("Tối đa 1000 dòng.") }
                switch value {
                case "trim": current = lines.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.joined(separator: "\n")
                case "uppercase": current = lines.map { $0.uppercased() }.joined(separator: "\n")
                case "lowercase": current = lines.map { $0.lowercased() }.joined(separator: "\n")
                case "removeEmpty": current = lines.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }.joined(separator: "\n")
                default: throw FlowError.unsupported
                }
            }
            guard current.utf8.count <= 1_000_000 else { throw FlowError.tooLarge }
            trace.append(Trace(action: step.action, size: current.utf8.count))
            } catch is CancellationError { throw CancellationError() }
            catch FlowError.denied { throw FlowError.denied }
            catch { throw FlowError.stepFailed(index + 1, error.localizedDescription) }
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
    You generate executable workflows for a Vietnamese iOS app. Return ONLY JSON: {"name":"...","summary":"...","steps":[{"action":"text","value":"...","extra":""}]}. Supported action names: \(Action.allCases.map(\.rawValue).joined(separator: ", ")). Each step consumes previous output (initially user input). text replaces it; append adds value; replace finds value and substitutes extra; date uses optional format; jsonValue uses top-level key value; contains uses value; httpGet/openURL require HTTPS URL in value; clipboardWrite copies current output; clipboardRead replaces it; showResult leaves output unchanged. {{input}} substitutes previous output in parameters. New actions: prepend: Thêm value vào đầu chuỗi. titlecase: Viết hoa đầu từ. removeDiacritics: Bỏ dấu và đổi đ/Đ thành d/D. normalizeWhitespace: Gộp khoảng trắng. wordCount: Đếm từ phân tách bởi khoảng trắng. lineCount: Đếm dòng; chuỗi rỗng có 0 dòng. reverseText: Đảo thứ tự ký tự. uniqueLines: Giữ dòng xuất hiện đầu tiên. sortLines: Sắp xếp dòng tăng dần. urlEncode: Percent-encoding thành phần URL. urlDecode: Giải mã percent-encoding. jsonPretty: Kiểm tra và định dạng JSON. jsonPath: Đọc object/array qua đường dẫn dấu chấm. splitJoin: Tách bằng value, nối bằng extra. addNumber: Cộng value vào số hiện tại. multiplyNumber: Nhân số hiện tại với value. roundNumber: Làm tròn số đến value chữ số thập phân. repeatText: Lặp chuỗi value lần, không lặp tác vụ. setVariable: Lưu đầu ra vào biến value, giữ nguyên đầu ra. getVariable: Thay đầu ra bằng biến value. ifContainsSkip: Nếu không chứa value, bỏ qua extra bước kế tiếp. ifEqualsSkip: Nếu khác value, bỏ qua extra bước kế tiếp. uuid: Sinh UUID ngẫu nhiên. {{var:name}} inserts saved variables; names are ASCII letters/digits/underscore, max 32. Conditions extra is 1–49 and must not exceed remaining steps. No arbitrary loops. fileReadText: Đọc UTF-8 từ tệp được chọn (tối đa 1 MB). fileInfo: Tên, kích thước và phần mở rộng của tệp được chọn, JSON. fileWriteText: Lưu đầu ra UTF-8 vào tệp tạm để chia sẻ. fileRenameCopy: Tạo bản sao tệp đã chọn với tên mới; không sửa tệp gốc. photoResize: Giữ tỷ lệ, xuất JPEG. photoCropSquare: Cắt giữa ảnh, xuất JPEG. photoWatermark: Đóng chữ ở góc dưới, xuất JPEG. photoConvert: Xuất ảnh theo định dạng. photoOCR: Apple Vision, trả văn bản. photoMetadata: JSON kích thước, định dạng, hướng và EXIF ngày chụp nếu có. videoThumbnail: Trích khung hình JPEG. videoAudio: Xuất M4A từ video. videoTrim: extra là số giây kết thúc; xuất MP4. aiText: Gửi chỉ dẫn và đầu ra hiện tại tới AI đã cấu hình; xác nhận từng lần. callPlugin: Chạy plugin đã cài chỉ xử lý dữ liệu, không cho gọi lồng. jumpForward: Bỏ qua 1–49 bước kế tiếp, có thể kết hợp điều kiện. mapLines: Lặp thao tác thuần trên tối đa 1000 dòng. Optional workflow.form: {"title":"Tên biểu mẫu","buttonTitle":"Chạy","fields":[{"key":"message","label":"Tin nhắn","kind":"multiline","required":true},{"key":"style","label":"Giọng","kind":"choice","options":["Lịch sự","Ngắn gọn"],"defaultValue":"Lịch sự"}]}. kind text/multiline/number/toggle/choice. 1–12 fields. Input is JSON object with string values; read via jsonPath or save input then restore. File actions operate only on user-selected file or latest generated file, never arbitrary paths; generated file share from runner.  Schema 3 is required for appearance or any db action. Optional workflow.appearance: {"theme":"jade","icon":"wallet","subtitle":"Quản lý chi tiêu","dashboard":{"collection":"expenses","amountField":"amount","amountLabel":"Tổng chi"}}. theme midnight/ocean/jade/rose/amber/violet; icon bolt/wallet/notebook/checklist/camera/chart/heart/sparkles. Dashboard shows local collection count, optional sum, records. No remote assets or arbitrary UI code. dbAppend: Lưu JSON object đầu vào (giá trị chuỗi) vào bộ sưu tập riêng của plugin; giữ đầu ra. dbList: Trả JSON array bản ghi gồm id, createdAt, fields. dbCount: Trả số bản ghi. dbSum: extra là key trường số; cộng các giá trị số hữu hạn. dbLatest: Trả JSON object fields của bản ghi cuối, hoặc lỗi nếu rỗng. Collection and field names ASCII letters/digits/underscore 1–32. dbAppend accepts JSON object string values (1–32 fields, max 8000 UTF-8 bytes per value), not array. Storage per installed workflow, no cross-plugin access, 500 total records/16 collections/800 KB. All database actions require user confirmation, dashboard manual record delete. Never embed secrets. For AI generation output Workflow JSON (form/appearance/steps); external export wrap in plugin schema 3. notificationReceived: require supplied event body; no listener. notificationBody: restore supplied body. regexMatch: value literal regex, extra group 0–9, exactly one nonempty match or error. regexReplace: value literal regex, extra literal replacement (not capture expansion). Safe regex subset: max 256 UTF-8 bytes, input max 8192 bytes, no unbounded * or +, no group repetition, no lookarounds or backreferences, bounded {n,m} max 64 and combined choices <=4096; optional ? allowed; (?i) and (?:...) allowed. speakText: value vi-VN/default or en-US; speak current output, retain output. For background automation use the dedicated notification App Intent for local text only, returns output; add Apple's Speak Text action afterwards. No direct notification access; iOS 27 trigger configured by user. No AI or network needed. Never invent actions, URLs, credentials, or data. If request cannot be implemented with these actions, return {"error":"Vietnamese explanation"}, never pretend. No executable code, no secret extraction. Do not execute anything. Max 50 steps. Use Vietnamese names and summary.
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
        format = Self.formatID; schemaVersion = workflow.appearance != nil || workflow.steps.contains(where: { $0.action.usesDatabase }) ? 3 : (workflow.form == nil ? 1 : 2); pluginID = workflow.plugin?.id ?? workflow.id
        self.revision = workflow.plugin?.revision ?? revision; self.author = workflow.plugin?.author ?? author
        var content = workflow; content.plugin = nil; self.workflow = content
    }
    public func validate() throws {
        guard format == Self.formatID, [1,2,3].contains(schemaVersion), workflow.form == nil || schemaVersion >= 2, (workflow.appearance == nil && !workflow.steps.contains(where: { $0.action.usesDatabase })) || schemaVersion == 3 else { throw FlowError.invalid("Định dạng hoặc phiên bản schema plugin chưa được hỗ trợ.") }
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
    Tạo file UTF-8 JSON tên <ten>.viepnplugin, KHÔNG markdown. schemaVersion 1 cho workflow thường; 2 cho form; 3 bắt buộc khi có appearance hoặc db action (có thể có form):
    {"format":"com.viepn.automation.plugin","schemaVersion":1,"pluginID":"<UUID mới hợp lệ>","revision":1,"author":"AI","workflow":{"name":"Tên tiếng Việt","summary":"Mô tả","steps":[{"action":"trim"},{"action":"uppercase"},{"action":"showResult"}]}}
    Giữ pluginID khi cập nhật và tăng revision. Không đặt plugin metadata bên trong workflow. Không đưa API key, mật khẩu, mã thực thi vào file. Chỉ sử dụng hành động được hỗ trợ. Nếu yêu cầu không hỗ trợ, giải thích thay vì xuất file giả.
    Hành động: \(Action.allCases.map(\.rawValue).joined(separator: ", ")). Mỗi bước nhận kết quả của bước trước. value là tham số chính; extra là văn bản thay thế cho replace. text thay đầu ra, append nối, date nhận định dạng, jsonValue nhận khóa cấp đầu, contains nhận từ tìm kiếm, httpGet/openURL nhận URL HTTPS, clipboardRead đọc, clipboardWrite ghi, showResult giữ kết quả. {{input}} chèn đầu ra trước vào tham số. Hành động mở rộng: prepend: Thêm value vào đầu chuỗi. titlecase: Viết hoa đầu từ. removeDiacritics: Bỏ dấu và đổi đ/Đ thành d/D. normalizeWhitespace: Gộp khoảng trắng. wordCount: Đếm từ phân tách bởi khoảng trắng. lineCount: Đếm dòng; chuỗi rỗng có 0 dòng. reverseText: Đảo thứ tự ký tự. uniqueLines: Giữ dòng xuất hiện đầu tiên. sortLines: Sắp xếp dòng tăng dần. urlEncode: Percent-encoding thành phần URL. urlDecode: Giải mã percent-encoding. jsonPretty: Kiểm tra và định dạng JSON. jsonPath: Đọc object/array qua đường dẫn dấu chấm. splitJoin: Tách bằng value, nối bằng extra. addNumber: Cộng value vào số hiện tại. multiplyNumber: Nhân số hiện tại với value. roundNumber: Làm tròn số đến value chữ số thập phân. repeatText: Lặp chuỗi value lần, không lặp tác vụ. setVariable: Lưu đầu ra vào biến value, giữ nguyên đầu ra. getVariable: Thay đầu ra bằng biến value. ifContainsSkip: Nếu không chứa value, bỏ qua extra bước kế tiếp. ifEqualsSkip: Nếu khác value, bỏ qua extra bước kế tiếp. uuid: Sinh UUID ngẫu nhiên. {{var:name}} chèn biến đã lưu. Biến cục bộ từng lần chạy; điều kiện chỉ bỏ qua bước về phía trước, extra từ 1–49 không vượt số bước còn lại. fileReadText: Đọc UTF-8 từ tệp được chọn (tối đa 1 MB). fileInfo: Tên, kích thước và phần mở rộng của tệp được chọn, JSON. fileWriteText: Lưu đầu ra UTF-8 vào tệp tạm để chia sẻ. fileRenameCopy: Tạo bản sao tệp đã chọn với tên mới; không sửa tệp gốc. photoResize: Giữ tỷ lệ, xuất JPEG. photoCropSquare: Cắt giữa ảnh, xuất JPEG. photoWatermark: Đóng chữ ở góc dưới, xuất JPEG. photoConvert: Xuất ảnh theo định dạng. photoOCR: Apple Vision, trả văn bản. photoMetadata: JSON kích thước, định dạng, hướng và EXIF ngày chụp nếu có. videoThumbnail: Trích khung hình JPEG. videoAudio: Xuất M4A từ video. videoTrim: extra là số giây kết thúc; xuất MP4. aiText: Gửi chỉ dẫn và đầu ra hiện tại tới AI đã cấu hình; xác nhận từng lần. callPlugin: Chạy plugin đã cài chỉ xử lý dữ liệu, không cho gọi lồng. jumpForward: Bỏ qua 1–49 bước kế tiếp, có thể kết hợp điều kiện. mapLines: Lặp thao tác thuần trên tối đa 1000 dòng. Optional workflow.form: {"title":"Tên biểu mẫu","buttonTitle":"Chạy","fields":[{"key":"message","label":"Tin nhắn","kind":"multiline","required":true},{"key":"style","label":"Giọng","kind":"choice","options":["Lịch sự","Ngắn gọn"],"defaultValue":"Lịch sự"}]}. kind text/multiline/number/toggle/choice. 1–12 fields. Input is JSON object with string values; read via jsonPath or save input then restore. File actions operate only on user-selected file or latest generated file, never arbitrary paths; generated file share from runner.  Schema 3 is required for appearance or any db action. Optional workflow.appearance: {"theme":"jade","icon":"wallet","subtitle":"Quản lý chi tiêu","dashboard":{"collection":"expenses","amountField":"amount","amountLabel":"Tổng chi"}}. theme midnight/ocean/jade/rose/amber/violet; icon bolt/wallet/notebook/checklist/camera/chart/heart/sparkles. Dashboard shows local collection count, optional sum, records. No remote assets or arbitrary UI code. dbAppend: Lưu JSON object đầu vào (giá trị chuỗi) vào bộ sưu tập riêng của plugin; giữ đầu ra. dbList: Trả JSON array bản ghi gồm id, createdAt, fields. dbCount: Trả số bản ghi. dbSum: extra là key trường số; cộng các giá trị số hữu hạn. dbLatest: Trả JSON object fields của bản ghi cuối, hoặc lỗi nếu rỗng. Collection and field names ASCII letters/digits/underscore 1–32. dbAppend accepts JSON object string values (1–32 fields, max 8000 UTF-8 bytes per value), not array. Storage per installed workflow, no cross-plugin access, 500 total records/16 collections/800 KB. All database actions require user confirmation, dashboard manual record delete. Never embed secrets. For AI generation output Workflow JSON (form/appearance/steps); external export wrap in plugin schema 3. notificationReceived: require supplied event body; no listener. notificationBody: restore supplied body. regexMatch: value literal regex, extra group 0–9, exactly one nonempty match or error. regexReplace: value literal regex, extra literal replacement (not capture expansion). Safe regex subset: max 256 UTF-8 bytes, input max 8192 bytes, no unbounded * or +, no group repetition, no lookarounds or backreferences, bounded {n,m} max 64 and combined choices <=4096; optional ? allowed; (?i) and (?:...) allowed. speakText: value vi-VN/default or en-US; speak current output, retain output. For background automation use the dedicated notification App Intent for local text only, returns output; add Apple's Speak Text action afterwards. No direct notification access; iOS 27 trigger configured by user. No AI or network needed. Tối đa 50 bước, mỗi tham số tối đa 10000 ký tự. Không tự thực thi.
    """ }
}


public enum WorkflowDiagnostics {
    public static func warnings(_ workflow: Workflow) -> [String] {
        var results: [String] = []
        do { try workflow.validate() } catch { results.append(error.localizedDescription) }
        if workflow.steps.contains(where: { $0.action.needsApproval }) { results.append("Có tác vụ bên ngoài; mô phỏng dừng trước tác vụ đó.") }
        var saved = Set<String>()
        for (index, step) in workflow.steps.enumerated() {
            if step.action == .getVariable && !saved.contains(step.value) { results.append("Bước \(index + 1): chưa thấy bước lưu biến \(step.value) trước đó.") }
            if step.action == .setVariable { saved.insert(step.value) }
        }
        if workflow.steps.contains(where: { [.ifContainsSkip, .ifEqualsSkip].contains($0.action) }) { results.append("Có điều kiện: một đầu vào không kiểm tra được mọi nhánh.") }
        return results
    }
    public static func simulate(_ workflow: Workflow, input: String) async throws -> RunResult {
        try await Engine().run(workflow, input: input) { action, _, _ in throw FlowError.invalid("Mô phỏng dừng trước \(action.title); không thực hiện tác vụ bên ngoài.") }
    }
}


public enum WorkflowOptimizer {
    public static func proposal(_ flow: Workflow) throws -> Workflow {
        try flow.validate()
        guard !flow.steps.contains(where: { [.ifEqualsSkip, .ifContainsSkip, .jumpForward].contains($0.action) }) else { return flow }
        let safe: Set<Action> = [.trim, .uppercase, .lowercase, .normalizeWhitespace, .uniqueLines, .sortLines]
        var copy = flow; var steps: [Step] = []
        for step in flow.steps {
            if let previous = steps.last, previous.action == step.action, safe.contains(step.action), previous.value.isEmpty, previous.extra.isEmpty, step.value.isEmpty, step.extra.isEmpty { continue }
            steps.append(step)
        }
        copy.steps = steps; try copy.validate(); return copy
    }
}


/// Home Screen links identify installed workflows, never execute commands or accept arbitrary input.
public enum WorkflowLaunchLink {
    public static let scheme = "viepnshortcuts"
    public static func url(for id: UUID) -> URL {
        var components = URLComponents()
        components.scheme = scheme; components.host = "open"; components.path = "/" + id.uuidString.lowercased()
        // Fixed scheme, host and UUID path always produce a valid URL.
        return components.url!
    }
    public static func identifier(from url: URL) throws -> UUID {
        guard let c = URLComponents(url: url, resolvingAgainstBaseURL: false),
              c.scheme?.lowercased() == scheme, c.host?.lowercased() == "open",
              c.user == nil, c.password == nil, c.port == nil, c.query == nil, c.fragment == nil,
              c.percentEncodedPath.count == 37, c.percentEncodedPath.hasPrefix("/"),
              let id = UUID(uuidString: String(c.percentEncodedPath.dropFirst())) else {
            throw FlowError.invalid("Liên kết phím tắt không hợp lệ.")
        }
        return id
    }
    public static func resolve(_ id: UUID, in workflows: [Workflow]) throws -> Workflow {
        let matches = workflows.filter { $0.id == id }
        guard matches.count == 1, let workflow = matches.first else {
            throw FlowError.invalid("Phím tắt không còn trong thư viện hoặc ID không hợp lệ. Hãy tạo lại biểu tượng từ plugin đã cài.")
        }
        try workflow.validate(); return workflow
    }
}


/// Deliberately bounded regex subset for untrusted plugin files. No evaluation of code.
public enum SafeRegex {
    public static func group(_ text: String) throws -> Int {
        guard let value = Int(text.isEmpty ? "0" : text), (0...9).contains(value) else { throw FlowError.invalid("Nhóm Regex phải từ 0 đến 9.") }; return value
    }
    public static func compile(_ pattern: String) throws -> NSRegularExpression {
        guard !pattern.isEmpty, pattern.utf8.count <= 256 else { throw FlowError.invalid("Regex tối đa 256 byte.") }
        let chars = Array(pattern); var i = 0; var inClass = false; var canRepeat = false; var budget = 1
        func multiply(_ choices: Int) throws {
            guard choices > 0, budget <= 4096 / choices else { throw FlowError.invalid("Regex có quá nhiều khả năng lặp.") }; budget *= choices
        }
        func unsupported() -> FlowError { .invalid("Regex chỉ hỗ trợ mẫu giới hạn; dùng {n,m} thay cho * hoặc +, không lặp nhóm, lookaround hoặc backreference.") }
        while i < chars.count {
            let c = chars[i]
            if c == "\\" {
                i += 1; guard i < chars.count else { throw unsupported() }
                let escaped = chars[i]
                guard !"0123456789kgpPQExXuUN".contains(escaped) else { throw unsupported() }
                if !inClass { canRepeat = true }
            } else if inClass {
                if c == "]" { inClass = false; canRepeat = true }
                else if c == "[" { throw unsupported() }
            } else {
                switch c {
                case "[": inClass = true; canRepeat = false
                case "(":
                    canRepeat = false
                    if i + 1 < chars.count && chars[i+1] == "?" {
                        let remaining = String(chars[i...])
                        if remaining.hasPrefix("(?i)") { i += 3 }
                        else if remaining.hasPrefix("(?:") { i += 2 }
                        else { throw unsupported() }
                    }
                case ")", "|", "^", "$": canRepeat = false
                case "*", "+": throw unsupported()
                case "?":
                    guard canRepeat else { throw unsupported() }; try multiply(2); canRepeat = false
                case "{":
                    guard canRepeat, let end = chars[(i+1)...].firstIndex(of: "}") else { throw unsupported() }
                    let parts = String(chars[(i+1)..<end]).split(separator: ",", omittingEmptySubsequences: false)
                    guard (1...2).contains(parts.count), let low = Int(parts[0]), let high = Int(parts.last!), low >= 0, high >= low, high <= 64 else { throw unsupported() }
                    try multiply(high-low+1); i = end; canRepeat = false
                case "}": throw unsupported()
                default: canRepeat = true
                }
            }
            i += 1
        }
        guard !inClass else { throw unsupported() }
        return try NSRegularExpression(pattern: pattern)
    }
    public static func match(_ pattern: String, in text: String, group: Int = 0) throws -> String {
        guard text.utf8.count <= 8192 else { throw FlowError.invalid("Regex nhận tối đa 8192 byte.") }
        let regex = try compile(pattern)
        let matches = regex.matches(in: text, range: NSRange(text.startIndex..., in: text))
        guard matches.count == 1, let match = matches.first, group >= 0, group < match.numberOfRanges, let range = Range(match.range(at: group), in: text), !range.isEmpty else { throw FlowError.invalid("Regex cần đúng một kết quả không rỗng; không tìm thấy hoặc có nhiều kết quả.") }
        return String(text[range])
    }
    public static func replace(_ pattern: String, in text: String, with replacement: String) throws -> String {
        guard text.utf8.count <= 8192, replacement.utf8.count <= 1024 else { throw FlowError.invalid("Regex vượt giới hạn dữ liệu.") }
        let regex = try compile(pattern)
        let matches = regex.matches(in: text, range: NSRange(text.startIndex..., in: text))
        guard matches.count <= 8193, matches.count * replacement.utf8.count + text.utf8.count <= 1_000_000 else { throw FlowError.tooLarge }
        return regex.stringByReplacingMatches(in: text, range: NSRange(text.startIndex..., in: text), withTemplate: NSRegularExpression.escapedTemplate(for: replacement))
    }
}
public enum NotificationAutomation {
    /// Only local, deterministic text transforms. Never permits data export, DB, clipboard or speech effects.
    public static func process(_ workflow: Workflow, body: String) async throws -> String {
        let allowed: Set<Action> = [.notificationReceived,.notificationBody,.regexMatch,.regexReplace,.text,.append,.prepend,.replace,.trim,.uppercase,.lowercase,.normalizeWhitespace,.setVariable,.getVariable,.ifContainsSkip,.ifEqualsSkip,.jumpForward,.contains,.showResult]
        guard workflow.form == nil, workflow.steps.contains(where: { $0.action.usesNotification }),
              workflow.steps.allSatisfy({ allowed.contains($0.action) }) else {
            throw FlowError.invalid("Automation chỉ nhận plugin xử lý thông báo thuần văn bản. Dùng hành động Đọc văn bản của Apple sau kết quả; không thêm speakText vào plugin automation.")
        }
        guard !body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, body.utf8.count <= 8192 else { throw FlowError.invalid("Nội dung thông báo rỗng hoặc quá dài.") }
        let result = try await Engine().run(workflow, input: body, notification: body) { _,_,_ in throw FlowError.denied }
        return result.output
    }
}


/// Export only removable Web Clips. No MDM enrollment, certificates, VPN or restrictions.
public struct HomeScreenClip {
    public let workflowID: UUID
    public let label: String
    public let iconPNG: Data
    public init(workflowID: UUID, label: String, iconPNG: Data) {
        self.workflowID = workflowID; self.label = label; self.iconPNG = iconPNG
    }
}
public enum HomeScreenProfile {
    public static func encode(_ clips: [HomeScreenClip]) throws -> Data {
        guard (1...20).contains(clips.count), Set(clips.map(\.workflowID)).count == clips.count else { throw FlowError.invalid("Chọn 1–20 plugin khác nhau.") }
        let profileID = UUID().uuidString.lowercased()
        var payloads: [[String: Any]] = []
        for clip in clips {
            let label = clip.label.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !label.isEmpty, label.count <= 40, !label.unicodeScalars.contains(where: { CharacterSet.controlCharacters.contains($0) }),
                  (8...256_000).contains(clip.iconPNG.count),
                  clip.iconPNG.starts(with: [137,80,78,71,13,10,26,10]) else {
                throw FlowError.invalid("Tên hoặc icon PNG không hợp lệ.")
            }
            let payloadID = UUID().uuidString.lowercased()
            payloads.append([
                "PayloadType": "com.apple.webClip.managed", "PayloadVersion": 1,
                "PayloadIdentifier": "com.viepn.ailife.webclip." + profileID + "." + payloadID,
                "PayloadUUID": payloadID, "PayloadDisplayName": label,
                "Label": label, "URL": WorkflowLaunchLink.url(for: clip.workflowID).absoluteString,
                "Icon": clip.iconPNG, "IsRemovable": true, "Precomposed": true, "FullScreen": false
            ])
        }
        let profile: [String: Any] = [
            "PayloadType": "Configuration", "PayloadVersion": 1,
            "PayloadIdentifier": "com.viepn.ailife.webclips." + profileID,
            "PayloadUUID": profileID, "PayloadDisplayName": "ViePN • Home Screen",
            "PayloadDescription": "Removable launcher icons only. No device management or network settings.",
            "PayloadOrganization": "ViePN", "PayloadRemovalDisallowed": false, "PayloadContent": payloads
        ]
        let data = try PropertyListSerialization.data(fromPropertyList: profile, format: .xml, options: 0)
        guard data.count <= 8_000_000 else { throw FlowError.tooLarge }
        return data
    }
}
