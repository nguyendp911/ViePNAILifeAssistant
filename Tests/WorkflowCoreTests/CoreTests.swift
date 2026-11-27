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


final class StudioTests: XCTestCase {
    func pure(_ steps: [Step], _ input: String = "") async throws -> String {
        let result = try await Engine().run(.init(name: "Studio", steps: steps), input: input) { _,_,_ in throw FlowError.denied }
        return result.output
    }
    func testVietnameseNormalization() async throws {
        let result = try await pure([.init(action: .normalizeWhitespace), .init(action: .removeDiacritics), .init(action: .uppercase)], "  Đà   Nẵng\n")
        XCTAssertEqual(result, "DA NANG")
    }
    func testVariablesAndInterpolation() async throws {
        let result = try await pure([.init(action: .setVariable, value: "original"), .init(action: .text, value: "Xin chào"), .init(action: .append, value: " {{var:original}}")], "Việt Nam")
        XCTAssertEqual(result, "Xin chào Việt Nam")
    }
    func testBranchBothWays() async throws {
        let steps: [Step] = [.init(action: .ifContainsSkip, value: "khẩn", extra: "1"), .init(action: .prepend, value: "! "), .init(action: .showResult)]
        let yes = try await pure(steps, "Khẩn cấp"); let no = try await pure(steps, "Bình thường")
        XCTAssertEqual(yes, "! Khẩn cấp"); XCTAssertEqual(no, "Bình thường")
    }
    func testJSONAndNumbers() async throws {
        let value = try await pure([.init(action: .jsonPath, value: "items.0.price"), .init(action: .multiplyNumber, value: "2"), .init(action: .roundNumber, value: "2")], "{\"items\":[{\"price\":12.345}]}")
        XCTAssertEqual(Double(value), 24.69)
    }
    func testBadBranchAndVariable() {
        XCTAssertThrowsError(try Workflow(name: "Bad", steps: [.init(action: .ifEqualsSkip, value: "x", extra: "1")]).validate())
        XCTAssertThrowsError(try Workflow(name: "Bad", steps: [.init(action: .setVariable, value: "x y")]).validate())
        XCTAssertThrowsError(try Workflow(name: "Bad", steps: [.init(action: .repeatText, value: "101")]).validate())
    }
    func testSimulationBlocksEffects() async {
        do { _ = try await WorkflowDiagnostics.simulate(.init(name: "Blocked", steps: [.init(action: .clipboardRead)]), input: ""); XCTFail("External effect should be blocked") }
        catch { XCTAssertTrue(error.localizedDescription.contains("Mô phỏng dừng")) }
    }
    func testEncodedURL() async throws {
        let value = try await pure([.init(action: .urlEncode), .init(action: .urlDecode)], "Việt Nam? &")
        XCTAssertEqual(value, "Việt Nam? &")
    }
    func testRepeatBound() async {
        do { _ = try await pure([.init(action: .repeatText, value: "100")], String(repeating: "x", count: 20_000)); XCTFail() }
        catch { XCTAssertTrue(error.localizedDescription.contains("giới hạn")) }
    }
    func testMissingVariableWarning() {
        XCTAssertFalse(WorkflowDiagnostics.warnings(.init(name: "Warn", steps: [.init(action: .getVariable, value: "missing")])).isEmpty)
    }
    func testVariableNotRecursive() async throws {
        let value = try await pure([.init(action: .setVariable, value: "a"), .init(action: .text, value: "{{var:a}}")], "{{input}}")
        XCTAssertEqual(value, "{{input}}")
    }
}


final class PluginStudio4Tests: XCTestCase {
    func testFormRoundTripAndInput() throws {
        var flow = Workflow(name:"Form",steps:[.init(action:.jsonPath,value:"message")])
        flow.form = PluginForm(title:"Input",fields:[.init(key:"message",label:"Message",kind:.text,required:true),.init(key:"enabled",label:"Enabled",kind:.toggle)])
        let p = PluginPackage(workflow:flow)
        XCTAssertEqual(p.schemaVersion,2)
        let decoded = try PluginPackage.decode(p.encode())
        let input = try XCTUnwrap(decoded.workflow.form).encodeInput(["message":"hello","enabled":"true"])
        XCTAssertEqual(try JSONDecoder().decode([String:String].self,from:Data(input.utf8))["message"],"hello")
        XCTAssertThrowsError(try decoded.workflow.form?.encodeInput(["message":"","enabled":"true"]))
    }
    func testDuplicateFormKeys() {
        let f = PluginForm(title:"Input",fields:[.init(key:"a",label:"A"),.init(key:"a",label:"B")])
        XCTAssertThrowsError(try f.validate())
    }
    func testSchemaOneRejectsForm() throws {
        var flow = Workflow(name:"Form",steps:[.init(action:.showResult)])
        flow.form = .init(title:"Input",fields:[.init(key:"a",label:"A")])
        let data = try PluginPackage(workflow:flow).encode()
        var obj = try XCTUnwrap(JSONSerialization.jsonObject(with:data) as? [String:Any]); obj["schemaVersion"] = 1
        XCTAssertThrowsError(try PluginPackage.decode(JSONSerialization.data(withJSONObject:obj)))
    }
    func testIfElse() async throws {
        let flow = Workflow(name:"If",steps:[.init(action:.ifEqualsSkip,value:"yes",extra:"2"),.init(action:.text,value:"Y"),.init(action:.jumpForward,value:"1"),.init(action:.text,value:"N"),.init(action:.showResult)])
        let yes = try await WorkflowDiagnostics.simulate(flow,input:"yes")
        let no = try await WorkflowDiagnostics.simulate(flow,input:"no")
        XCTAssertEqual(yes.output,"Y"); XCTAssertEqual(no.output,"N")
    }
    func testMapLines() async throws {
        let flow = Workflow(name:"Map",steps:[.init(action:.mapLines,value:"trim"),.init(action:.mapLines,value:"removeEmpty")])
        let result = try await WorkflowDiagnostics.simulate(flow,input:" A \n \n B ")
        XCTAssertEqual(result.output,"A\nB")
    }
    func testOptimizer() throws {
        let flow = Workflow(name:"Opt",steps:[.init(action:.trim),.init(action:.trim),.init(action:.uppercase)])
        XCTAssertEqual(try WorkflowOptimizer.proposal(flow).steps.count,2)
        let branch = Workflow(name:"Branch",steps:[.init(action:.ifEqualsSkip,value:"x",extra:"1"),.init(action:.trim),.init(action:.trim)])
        XCTAssertEqual(try WorkflowOptimizer.proposal(branch).steps.count,3)
    }
    func testVideoRangeTransport() async throws {
        let flow = Workflow(name:"Video",steps:[.init(action:.videoTrim,value:"1",extra:"3")])
        let result = try await Engine().run(flow) { action,value,_ in
            XCTAssertEqual(action,.videoTrim)
            XCTAssertEqual(try JSONDecoder().decode([String].self,from:Data(value.utf8)),["1","3"])
            return "done"
        }
        XCTAssertEqual(result.output,"done")
    }
    func testMediaSimulationBlocked() async {
        do { _ = try await WorkflowDiagnostics.simulate(.init(name:"OCR",steps:[.init(action:.photoOCR)]),input:""); XCTFail("Should stop before photo access") }
        catch { XCTAssertTrue(error.localizedDescription.contains("Mô phỏng dừng")) }
    }
    func testPluginCallRejectsInvalidID() {
        XCTAssertThrowsError(try Workflow(name:"Call",steps:[.init(action:.callPlugin,value:"invalid")]).validate())
    }
    func testSDKExamples() throws {
        let root = URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let examples = try FileManager.default.contentsOfDirectory(at:root.appendingPathComponent("SDK/examples"),includingPropertiesForKeys:nil).filter{$0.pathExtension=="viepnplugin"}
        XCTAssertGreaterThanOrEqual(examples.count,6)
        for url in examples { _ = try PluginPackage.decode(Data(contentsOf:url)) }
    }
}
