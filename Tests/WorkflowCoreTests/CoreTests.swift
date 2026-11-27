import XCTest
@testable import WorkflowCore
final class CoreTests: XCTestCase {
    func testPipeline() async throws {
        let result = try await Engine().run(.init(name: "Test", steps: [.init(action: .trim), .init(action: .uppercase), .init(action: .append, value: "!")]), input: "  xin chào ") { _,_,_ in throw FlowError.denied }
        XCTAssertEqual(result.output, "XIN CHÀO!"); XCTAssertEqual(result.trace.count, 3)
    }
    func testJSON() async throws {
        let result = try await Engine().run(.init(name: "JSON", steps: [.init(action: .jsonValue, value: "a")]), input: "{\"a\":42}") { _,_,_ in throw FlowError.denied }
        XCTAssertEqual(result.output, "42")
    }
    func testUnknownAction() { XCTAssertThrowsError(try AIParser.parse("{\"name\":\"X\",\"steps\":[{\"action\":\"deleteEverything\"}]}")) }
    func testHTTPS() { XCTAssertThrowsError(try Engine.safeURL("http://example.com")); XCTAssertThrowsError(try Engine.safeURL("https://user:pass@example.com")) }
    func testAI() throws { let flow = try AIParser.parse("{\"name\":\"X\",\"steps\":[{\"action\":\"uppercase\"}]}"); XCTAssertEqual(flow.steps.first?.action, .uppercase) }
    func testEffectDenied() async { do { _ = try await Engine().run(.init(name: "X", steps: [.init(action: .clipboardRead)])) { _,_,_ in throw FlowError.denied }; XCTFail() } catch { XCTAssertEqual(error.localizedDescription, FlowError.denied.localizedDescription) } }
    func testEmpty() { XCTAssertThrowsError(try Workflow(name: "X", steps: []).validate()) }
    func testBase64() async throws { let result = try await Engine().run(.init(name: "X", steps: [.init(action: .base64), .init(action: .decodeBase64)]), input: "Việt Nam") { _,_,_ in throw FlowError.denied }; XCTAssertEqual(result.output, "Việt Nam") }
}

final class PluginTests: XCTestCase {
    func testRoundTripAndExecution() async throws {
        let source = Workflow(name: "Plugin", steps: [.init(action: .trim), .init(action: .uppercase)])
        let package = try PluginPackage.decode(PluginPackage(workflow: source, author: "AI").encode())
        let installed = try package.install(into: [])
        XCTAssertEqual(installed.count, 1)
        XCTAssertEqual(installed[0].plugin?.id, source.id)
        let result = try await Engine().run(installed[0], input: "  xin chào  ") { _,_,_ in throw FlowError.denied }
        XCTAssertEqual(result.output, "XIN CHÀO")
        XCTAssertEqual(try JSONDecoder().decode([Workflow].self, from: JSONEncoder().encode(installed)), installed)
    }
    func testUpdateAndDowngrade() throws {
        var source = Workflow(name: "V1", steps: [.init(action: .count)])
        let old = PluginPackage(workflow: source)
        let installed = try old.install(into: [])
        source.name = "V2"
        let updated = try PluginPackage(workflow: source, revision: 2).install(into: installed)
        XCTAssertEqual(updated.count, 1); XCTAssertEqual(updated[0].id, installed[0].id)
        XCTAssertEqual(updated[0].plugin?.revision, 2); XCTAssertEqual(updated[0].name, "V2")
        XCTAssertThrowsError(try old.install(into: updated))
        XCTAssertEqual(PluginPackage(workflow: updated[0]).pluginID, source.id)
    }
    func testSchemaAndFormat() throws {
        let p = PluginPackage(workflow: .init(name: "Test", steps: [.init(action: .count)]))
        let raw = String(decoding: try p.encode(), as: UTF8.self)
        XCTAssertThrowsError(try PluginPackage.decode(Data(raw.replacingOccurrences(of: "\"schemaVersion\" : 1", with: "\"schemaVersion\" : 99").utf8)))
        XCTAssertThrowsError(try PluginPackage.decode(Data(raw.replacingOccurrences(of: PluginPackage.formatID, with: "other").utf8)))
        XCTAssertThrowsError(try PluginPackage.decode(Data(raw.replacingOccurrences(of: "\"count\"", with: "\"runCode\"").utf8)))
    }
    func testPermissionsAndLimits() throws {
        let p = PluginPackage(workflow: .init(name: "Test", steps: [.init(action: .clipboardRead), .init(action: .clipboardRead), .init(action: .clipboardWrite), .init(action: .showResult)]))
        XCTAssertEqual(p.permissions, [.clipboardRead, .clipboardWrite])
        XCTAssertThrowsError(try PluginPackage.decode(Data(repeating: 0, count: PluginPackage.maximumBytes + 1)))
        XCTAssertThrowsError(try PluginPackage(workflow: .init(name: "Invalid", steps: [.init(action: .httpGet, value: "http://example.com")])).encode())
    }
    func testAIImportCannotSetPluginIdentity() throws {
        let flow = Workflow(name: "X", steps: [.init(action: .count)])
        let installed = try PluginPackage(workflow: flow).install(into: [])[0]
        let parsed = try AIParser.parse(String(decoding: JSONEncoder().encode(installed), as: UTF8.self))
        XCTAssertNil(parsed.plugin); XCTAssertNotEqual(parsed.id, installed.id)
    }
    func testBundledExamples() throws {
        let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Plugins")
        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil).filter { $0.pathExtension == "viepnplugin" }
        XCTAssertEqual(files.count, 3)
        for file in files { let package = try PluginPackage.decode(Data(contentsOf: file)); XCTAssertEqual(try package.install(into: []).count, 1) }
    }
}
